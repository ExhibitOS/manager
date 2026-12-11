// SPDX-License-Identifier: Apache-2.0
//! On the original job, credit one bounded raster at a time.
use super::{
    DetailCleanup, DetailJournal, DirectoryIdentity, DirectoryPin, OsStr, Result, Status,
    check_private_detail_directory, detail_directory_names, detail_stat_at, digest, err,
    hash_valid, open_detail_at,
    ordinary_wire::{Raster, Selector, Start},
    owned_child_group_absent,
};
use serde::Serialize;

const CHUNK_LIMIT: usize = 1024 * 1024;

fn held() -> crate::LifecycleError {
    err("NATIVE_STATIC_STOP_PENDING")
}

#[derive(Debug, Eq, PartialEq, Serialize)]
#[serde(
    tag = "kind",
    rename_all = "kebab-case",
    rename_all_fields = "camelCase"
)]
pub(super) enum Credit<'a> {
    Pending,
    RasterCredit {
        base_manifest_sha256: &'a str,
        index: usize,
        offset: usize,
        max_bytes: usize,
    },
    CaptureReturned {
        base_manifest_sha256: &'a str,
    },
}

enum RasterState {
    Receiving(Vec<u8>),
    Ready(Vec<u8>),
    Sending,
    Held,
}

pub(super) struct Rasters {
    base: String,
    roster: Vec<Raster>,
    index: usize,
    outstanding: Option<(usize, usize, usize)>,
    state: RasterState,
}

impl Rasters {
    // The closed roster parser checked dimensions, unique slots and all
    // aggregate limits. The job still has to rejoin its original plan and the
    // Worker's exact resource-credit exchange before creating this receiver.
    pub(super) fn new(base: String, roster: Vec<Raster>) -> Result<Self> {
        if roster.is_empty() {
            return Err(held());
        }
        Ok(Self {
            base,
            roster,
            index: 0,
            outstanding: None,
            state: RasterState::Receiving(Vec::new()),
        })
    }

    pub(super) fn offer(&mut self) -> Result<Credit<'_>> {
        let output = match &self.state {
            RasterState::Held => return Err(held()),
            RasterState::Ready(_) | RasterState::Sending => Credit::Pending,
            RasterState::Receiving(bytes) => {
                if let Some(row) = self.roster.get(self.index) {
                    let offset = bytes.len();
                    let max_bytes =
                        CHUNK_LIMIT.min((row.bytes as usize).checked_sub(offset).ok_or_else(held)?);
                    if max_bytes == 0 {
                        return Err(held());
                    }
                    let expected = (self.index, offset, max_bytes);
                    if self.outstanding.is_some_and(|credit| credit != expected) {
                        return Err(held());
                    }
                    self.outstanding = Some(expected);
                    Credit::RasterCredit {
                        base_manifest_sha256: &self.base,
                        index: self.index,
                        offset,
                        max_bytes,
                    }
                } else {
                    Credit::CaptureReturned {
                        base_manifest_sha256: &self.base,
                    }
                }
            }
        };
        Ok(output)
    }

    pub(super) fn accept(
        &mut self,
        base: &str,
        index: usize,
        offset: usize,
        data: &[u8],
    ) -> Result<()> {
        let RasterState::Receiving(bytes) = &mut self.state else {
            return Err(held());
        };
        let (expected_index, expected_offset, max_bytes) = self.outstanding.ok_or_else(held)?;
        if base != self.base
            || index != expected_index
            || offset != expected_offset
            || offset != bytes.len()
            || data.is_empty()
            || data.len() > max_bytes
        {
            return Err(held());
        }
        let row = self.roster.get(index).ok_or_else(held)?;
        bytes.extend_from_slice(data);
        // Spending the credit and advancing the frontier are one exclusive
        // mutation. A duplicate cannot be mistaken for another raster chunk.
        self.outstanding = None;
        if bytes.len() as u64 == row.bytes {
            if digest(bytes) != row.sha256 {
                bytes.fill(0);
                self.state = RasterState::Held;
                return Err(held());
            }
            let complete = std::mem::take(bytes);
            self.state = RasterState::Ready(complete);
        }
        Ok(())
    }

    pub(super) fn take_verified(&mut self) -> Option<(usize, Vec<u8>)> {
        let RasterState::Ready(bytes) = &mut self.state else {
            return None;
        };
        let bytes = std::mem::take(bytes);
        self.state = RasterState::Sending;
        Some((self.index, bytes))
    }

    pub(super) fn worker_write_returned(&mut self, index: usize) -> Result<()> {
        if index != self.index || !matches!(self.state, RasterState::Sending) {
            return Err(held());
        }
        self.index += 1;
        self.state = RasterState::Receiving(Vec::new());
        Ok(())
    }

    pub(super) fn has_returned(&self, base: &str) -> bool {
        base == self.base
            && self.index == self.roster.len()
            && self.outstanding.is_none()
            && matches!(&self.state, RasterState::Receiving(bytes) if bytes.is_empty())
    }
}

/// A pre-allocation record is tied to exactly one Start. Once either allocator
/// might have observed the request, lack of a reply is held, never a tombstone.
pub(super) struct Allocation {
    attempt: Start,
    started: bool,
    no_allocation: bool,
}

impl Allocation {
    pub(super) fn new(attempt: Start) -> Self {
        Self {
            attempt,
            started: false,
            no_allocation: false,
        }
    }

    pub(super) fn start_allocating(&mut self) -> Result<()> {
        if self.started || self.no_allocation {
            return Err(held());
        }
        self.started = true;
        Ok(())
    }

    pub(super) fn record_no_allocation(&mut self) -> Result<()> {
        if self.started {
            return Err(held());
        }
        self.no_allocation = true;
        Ok(())
    }

    pub(super) fn read_no_allocation(&self, selector: &Selector) -> Option<serde_json::Value> {
        if !self.no_allocation
            || selector.job_id.is_some()
            || selector.kind != self.attempt.kind
            || selector.attempt_id != self.attempt.attempt_id
            || selector.runtime_generation != self.attempt.runtime_generation
        {
            return None;
        }
        Some(serde_json::json!({"format":2,"state":"not-allocated","ordinaryBake":self.attempt}))
    }
}

enum AppCapture {
    BeforeOffer,
    Offered(String),
    Returned,
}

/// Per-job cancellation admission. The controller still owns the original
/// Worker and durable no-promotion verification before creating a terminal.
pub(super) struct Cancellation {
    owner: Selector,
    app: AppCapture,
    requested: bool,
}

impl Cancellation {
    pub(super) fn new(owner: Selector) -> Result<Self> {
        if !owner.valid(true) {
            return Err(held());
        }
        Ok(Self {
            owner,
            app: AppCapture::BeforeOffer,
            requested: false,
        })
    }

    pub(super) fn issue_observer(&mut self, base: String) -> Result<()> {
        if self.requested || !hash_valid(&base) || !matches!(self.app, AppCapture::BeforeOffer) {
            return Err(held());
        }
        self.app = AppCapture::Offered(base);
        Ok(())
    }

    pub(super) fn accept_app_return(&mut self, owner: &Selector, base: &str) -> Result<()> {
        if self.requested
            || owner != &self.owner
            || !matches!(&self.app, AppCapture::Offered(original) if original == base)
        {
            return Err(held());
        }
        self.app = AppCapture::Returned;
        Ok(())
    }

    // Call while holding the same job lock used by promotion. The caller may
    // close only this Worker's original input when this request first spends.
    pub(super) fn request(&mut self, owner: &Selector) -> Result<()> {
        if self.requested || owner != &self.owner || matches!(self.app, AppCapture::Offered(_)) {
            return Err(held());
        }
        self.requested = true;
        Ok(())
    }

    pub(super) fn requested(&self) -> bool {
        self.requested
    }

    /// Project only an authenticated, durably retained cancellation journal.
    /// Callers must read both original records from the ordinary job's own
    /// terminal store. Uncertainty cannot turn into a cancelled projection.
    pub(super) fn cancelled_status(
        &self,
        journal: &DetailJournal,
        settled: &Status,
    ) -> Result<serde_json::Value> {
        if !self.requested()
            || self.owner.job_id.as_deref() != Some(journal.status.job_id.as_str())
            || journal.runtime_generation != self.owner.runtime_generation
            || journal.status.private_editor
            || journal.status.room_indirect.is_some()
            || journal.status.room_indirect_binding.is_some()
            || !matches!(journal.cleanup, Some(DetailCleanup::Cancelled))
            || settled != &DetailCleanup::Cancelled.status(journal)
            || journal
                .child_group
                .is_some_and(|group| !journal.child_returned || !owned_child_group_absent(group))
        {
            return Err(held());
        }
        let parent = DirectoryPin::open(settled.output.parent().ok_or_else(held)?)?;
        let parent_file = parent.try_clone_file()?;
        if DirectoryIdentity::read(&parent_file)? != journal.parent
            || detail_stat_at(&parent_file, OsStr::new(&journal.destination_basename))?.is_some()
        {
            return Err(held());
        }
        let wrapper_name = journal.wrapper_name();
        let wrapper_name = OsStr::new(&wrapper_name);
        if detail_stat_at(&parent_file, wrapper_name)?.is_some() {
            let wrapper = open_detail_at(
                &parent_file,
                wrapper_name,
                libc::O_RDONLY | libc::O_DIRECTORY,
            )?;
            check_private_detail_directory(&wrapper)?;
            if DirectoryIdentity::read(&wrapper)? != journal.wrapper {
                return Err(held());
            }
            detail_directory_names(&wrapper, 0)?;
        }
        parent.check()?;
        if detail_stat_at(&parent_file, OsStr::new(&journal.destination_basename))?.is_some() {
            return Err(held());
        }
        let mut status = serde_json::to_value(settled).map_err(|_| held())?;
        status["format"] = serde_json::json!(2);
        status["ordinaryBake"] = serde_json::json!(Start {
            kind: self.owner.kind,
            attempt_id: self.owner.attempt_id.clone(),
            runtime_generation: self.owner.runtime_generation.clone()
        });
        Ok(status)
    }
}

impl Drop for Rasters {
    fn drop(&mut self) {
        if let RasterState::Receiving(bytes) | RasterState::Ready(bytes) = &mut self.state {
            bytes.fill(0);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::super::ordinary_wire::Quality;
    use super::*;

    #[test]
    fn exact_raster_credit_moves_after_sha_and_one_worker_write() {
        let base = "a".repeat(64);
        let row = |pixels: &[u8]| Raster {
            quality: Quality::Compact,
            light: "fixture".into(),
            width: 1,
            height: 1,
            sha256: digest(pixels),
            bytes: pixels.len() as u64,
        };
        let mut batch = Rasters::new(base.clone(), vec![row(&[0, 1, 2, 3])]).unwrap();
        assert_eq!(
            batch.offer().unwrap(),
            Credit::RasterCredit {
                base_manifest_sha256: &base,
                index: 0,
                offset: 0,
                max_bytes: 4
            }
        );
        assert!(batch.accept(&base, 0, 1, &[0, 1]).is_err());
        batch.accept(&base, 0, 0, &[0, 1]).unwrap();
        assert_eq!(
            batch.offer().unwrap(),
            Credit::RasterCredit {
                base_manifest_sha256: &base,
                index: 0,
                offset: 2,
                max_bytes: 2
            }
        );
        assert!(batch.accept(&base, 0, 0, &[0, 1]).is_err());
        batch.accept(&base, 0, 2, &[2, 3]).unwrap();
        assert_eq!(batch.offer().unwrap(), Credit::Pending);
        assert!(!batch.has_returned(&base));
        assert_eq!(batch.take_verified().unwrap(), (0, vec![0, 1, 2, 3]));
        assert!(batch.take_verified().is_none());
        assert!(batch.worker_write_returned(1).is_err());
        batch.worker_write_returned(0).unwrap();
        assert!(batch.has_returned(&base));
        assert!(!batch.has_returned(&"b".repeat(64)));
        assert_eq!(
            batch.offer().unwrap(),
            Credit::CaptureReturned {
                base_manifest_sha256: &base
            }
        );
        let mut invalid = Rasters::new(base.clone(), vec![row(&[0, 1, 2, 3])]).unwrap();
        invalid.offer().unwrap();
        assert!(invalid.accept(&base, 0, 0, &[4; 4]).is_err());
        assert!(invalid.offer().is_err());
    }

    #[test]
    fn cancellation_requires_original_app_return_after_observer_offer() {
        use super::super::ordinary_wire::Kind;
        let owner = Selector {
            kind: Kind::OrdinaryStaticShadowV1,
            attempt_id: "11111111-1111-4111-8111-111111111111".into(),
            runtime_generation: "22222222-2222-4222-8222-222222222222".into(),
            job_id: Some("33333333-3333-4333-8333-333333333333".into()),
        };
        let other = Selector {
            runtime_generation: owner.attempt_id.clone(),
            ..owner.clone()
        };
        let mut cancelled = Cancellation::new(owner.clone()).unwrap();
        let base = "a".repeat(64);
        cancelled.issue_observer(base.clone()).unwrap();
        assert!(cancelled.request(&owner).is_err());
        assert!(cancelled.accept_app_return(&other, &base).is_err());
        assert!(cancelled.accept_app_return(&owner, "other-base").is_err());
        cancelled.accept_app_return(&owner, &base).unwrap();
        assert!(cancelled.request(&other).is_err());
        cancelled.request(&owner).unwrap();
        assert!(cancelled.requested());
        assert!(cancelled.request(&owner).is_err());
        let unallocated = Selector {
            job_id: None,
            ..owner.clone()
        };
        let mut allocation = Allocation::new(Start {
            kind: owner.kind,
            attempt_id: owner.attempt_id,
            runtime_generation: owner.runtime_generation,
        });
        assert!(allocation.read_no_allocation(&unallocated).is_none());
        allocation.start_allocating().unwrap();
        assert!(allocation.record_no_allocation().is_err());
        assert!(allocation.read_no_allocation(&unallocated).is_none());
    }
}
