// SPDX-License-Identifier: Apache-2.0
//! Drives one Bake on the Runtime Session lent by its original Host.
use super::{
    Arc, Input, InstallationController, Instant, Mutex, OwnedChild, Result, SavedHead, Session,
    Status, Uuid, bad, err,
    ordinary_active::{Active, Cancelled, Launch},
    ordinary_job::{Peer, WorkerOwner},
    ordinary_output::Completed,
    ordinary_wire::{Capture, Selector, Source},
    ordinary_worker::{self, Planner, Start},
    owned_child_group_absent, stop_detail_child, thread, uuid,
};
use crate::{
    installations::native_document::DocumentState,
    native_payload::OrdinaryBakeResources,
    native_runtime::{OrdinaryBakeAuthorityReply, OrdinaryBakeAuthoritySettlement},
};
use std::{
    sync::atomic::{AtomicBool, Ordering},
    time::{Duration, SystemTime, UNIX_EPOCH},
};

const WORKER_WINDOW: Duration = Duration::from_secs(720);

pub(crate) struct Work {
    controller: Arc<InstallationController>,
    token: String,
    resources: OrdinaryBakeResources,
    head: SavedHead,
    document: DocumentState,
    status: Status,
    scope: Selector,
    peer: Peer,
    gate: Arc<Mutex<()>>,
    settlement_started: Arc<AtomicBool>,
    active: Option<Active>,
    deadline: Instant,
    expires_at_ms: u64,
    port: u16,
}

#[derive(Clone)]
pub(crate) struct Owner {
    scope: Selector,
    peer: Peer,
    gate: Arc<Mutex<()>>,
    settlement_started: Arc<AtomicBool>,
}

pub(crate) enum Outcome {
    Completed(Completed),
    Cancelled(Cancelled),
}

impl Work {
    pub(crate) fn admit(
        controller: Arc<InstallationController>,
        token: String,
        input: Input,
        session: &mut Session,
    ) -> Result<(Self, Owner)> {
        if !input.checked_ordinary_start() || !uuid(&input.publication_id) {
            return Err(bad());
        }
        let parent = input.output_parent_identity.ok_or_else(bad)?;
        let attempt = input.ordinary_bake.ok_or_else(bad)?;
        let head = input.saved_head.ok_or_else(bad)?;
        let resources = session.ordinary_bake_resources(&attempt.runtime_generation)?;
        let runtime = session.status()?;
        let document = controller.native_document(&token)?;
        let job_id = Uuid::new_v4().to_string();
        let deadline = Instant::now() + WORKER_WINDOW;
        let expires_at_ms = SystemTime::now()
            .checked_add(WORKER_WINDOW)
            .and_then(|expiry| expiry.duration_since(UNIX_EPOCH).ok())
            .and_then(|expiry| u64::try_from(expiry.as_millis()).ok())
            .ok_or_else(bad)?;
        head.ordinary_bake_authority_job(&document, &input.publication_id, &job_id, expires_at_ms)?;
        let scope = Selector {
            kind: attempt.kind,
            attempt_id: attempt.attempt_id,
            runtime_generation: attempt.runtime_generation,
            job_id: Some(job_id.clone()),
        };
        let peer = Peer::new(scope.clone(), deadline)?;
        let status = Status {
            format: 1,
            job_id,
            workspace_id: document.workspace_id.clone(),
            tenant_id: document.tenant_id.clone(),
            principal_id: document.principal_id.clone(),
            publication_id: input.publication_id,
            revision_sha256: head.revision_sha256.clone(),
            output: input.output,
            output_parent_identity: Some(parent),
            state: "running".into(),
            private_editor: false,
            room_indirect: None,
            room_indirect_binding: None,
            receipt: None,
            error_code: None,
        };
        let output_parent = super::pinned_output_parent(&status)?.ok_or_else(bad)?;
        let parent = output_parent.try_clone_file()?;
        if super::detail_stat_at(&parent, status.output.file_name().ok_or_else(bad)?)?.is_some() {
            return Err(err("NATIVE_STATIC_OUTPUT_EXISTS"));
        }
        let active = Active::create(
            controller.clone(),
            token.clone(),
            scope.clone(),
            status.clone(),
            resources.manifest_sha256.clone(),
        )?;
        let gate = Arc::new(Mutex::new(()));
        let settlement_started = Arc::new(AtomicBool::new(false));
        let owner = Owner {
            scope: scope.clone(),
            peer: peer.clone(),
            gate: gate.clone(),
            settlement_started: settlement_started.clone(),
        };
        Ok((
            Self {
                controller,
                token,
                resources,
                head,
                document,
                status,
                scope,
                peer,
                gate,
                settlement_started,
                active: Some(active),
                deadline,
                expires_at_ms,
                port: runtime.ports.web,
            },
            owner,
        ))
    }

    fn rejoin_saved(&self) -> Result<()> {
        if self.controller.native_document(&self.token)? != self.document {
            return Err(err("NATIVE_DOCUMENT_STATE_CHANGED"));
        }
        Ok(())
    }

    pub(crate) fn admitted_reply(&self) -> Result<serde_json::Value> {
        let mut scope = self.scope.clone();
        scope.job_id = None;
        let mut value = serde_json::to_value(&self.status).map_err(|_| bad())?;
        value["format"] = serde_json::json!(2);
        value["ordinaryBake"] = serde_json::to_value(scope).map_err(|_| bad())?;
        Ok(value)
    }

    /// Do not hold the Host state lock while exchanging Worker/observer frames.
    /// The caller lends the original Session and installs the completed result
    /// under the same gate used by an explicit cancellation request.
    pub(crate) fn run(
        mut self,
        session: &mut Session,
        current: &impl Fn() -> Result<()>,
        retain: impl FnOnce(Outcome) -> Result<()>,
    ) -> Result<()> {
        let mut active = self.active.take().ok_or_else(bad)?;
        let check = || {
            current()?;
            self.peer.check()
        };
        let job = self.head.ordinary_bake_authority_job(
            &self.document,
            &self.status.publication_id,
            &self.status.job_id,
            self.expires_at_ms,
        )?;
        let prepared = (|| {
            check()?;
            self.rejoin_saved()?;
            session.check_ordinary_bake_session(&self.scope.runtime_generation)?;
            let stage = active.create_stage(&check)?;
            let OrdinaryBakeAuthorityReply::Prepared { reservation } = session
                .ordinary_bake_authority(
                    &self.scope.runtime_generation,
                    &job,
                    None,
                    self.deadline,
                    self.peer.cancelled(),
                )?
            else {
                return Err(bad());
            };
            self.rejoin_saved()?;
            Ok((stage, reservation))
        })();
        let (stage, reservation) = match prepared {
            Ok(value) => value,
            Err(error) => return self.cancel_if_requested(active, None, error, current, retain),
        };
        let (mut child, journal) =
            match active.launch_worker(&stage, &self.resources, self.port, &check) {
                Ok(Launch::Started(child, journal)) => (child, journal),
                Ok(Launch::Unrecorded(mut child, error)) => {
                    hold_until_worker_returned(&mut child);
                    return Err(error);
                }
                Err(error) => {
                    return self.cancel_if_requested(active, None, error, current, retain);
                }
            };
        let origin = format!("http://127.0.0.1:{}", self.port);
        let start = Start {
            job_id: &self.status.job_id,
            runtime_generation: &self.scope.runtime_generation,
            workspace_id: &self.status.workspace_id,
            tenant_id: &self.status.tenant_id,
            principal_id: &self.status.principal_id,
            publication_id: &self.status.publication_id,
            revision_sha256: &self.status.revision_sha256,
            origin: &origin,
            runtime_manifest_sha256: &self.resources.manifest_sha256,
            renderer_sha256: &self.resources.renderer_sha256,
            planner: Planner {
                bytes: self.resources.planner_bytes,
                sha256: &self.resources.planner_sha256,
                shared_stage_bytes: self.resources.stage_reader_bytes,
                shared_stage_sha256: &self.resources.stage_reader_sha256,
            },
            reservation_id: &reservation,
        };
        let returned = {
            let mut owner = WorkerOwner::new(
                &self.peer,
                |receipt: &super::Receipt| active.verified_staging(receipt),
                |receipt: &super::Receipt, source: &Source, id: &str, deadline| {
                    if id != reservation || receipt.index_sha256 != source.index_sha256 {
                        return Err(bad());
                    }
                    self.rejoin_saved()?;
                    let settlement = OrdinaryBakeAuthoritySettlement::complete(
                        id,
                        &source.index_sha256,
                        &source.body_sha256,
                        &receipt.manifest_sha256,
                    );
                    {
                        let _gate = self.gate.lock().map_err(|_| bad())?;
                        check()?;
                        self.settlement_started.store(true, Ordering::Release);
                    }
                    match session.ordinary_bake_authority(
                        &self.scope.runtime_generation,
                        &job,
                        Some(settlement),
                        deadline,
                        self.peer.cancelled(),
                    )? {
                        OrdinaryBakeAuthorityReply::Settled => Ok(()),
                        OrdinaryBakeAuthorityReply::Prepared { .. } => Err(bad()),
                    }
                },
            );
            ordinary_worker::exchange(
                &mut child.0,
                &stage,
                &journal,
                &start,
                &mut owner,
                self.deadline,
                &check,
            )
        };
        let returned = match returned {
            Ok(returned) => returned,
            Err(error) => {
                hold_until_worker_returned(&mut child);
                return self.cancel_if_requested(
                    active,
                    Some(child.0.id()),
                    error,
                    current,
                    retain,
                );
            }
        };
        let commit = self.gate.lock().map_err(|_| bad())?;
        if let Err(error) = check() {
            drop(commit);
            return self.cancel_if_requested(active, Some(child.0.id()), error, current, retain);
        }
        self.rejoin_saved()?;
        let promotion = returned.into_promotion(&active.verified_journal()?, &self.scope)?;
        let completed = active.complete(promotion, &stage, &commit, &check)?;
        retain(Outcome::Completed(completed))
    }

    fn cancel_if_requested(
        &self,
        active: Active,
        original_group: Option<u32>,
        error: crate::LifecycleError,
        current: &impl Fn() -> Result<()>,
        retain: impl FnOnce(Outcome) -> Result<()>,
    ) -> Result<()> {
        // A local cancellation covers the original Worker and file stage.
        // An unused Prepare reservation expires in its original API session.
        if !self.peer.cancelled().load(Ordering::Acquire) {
            return Err(error);
        }
        let commit = self.gate.lock().map_err(|_| bad())?;
        if self.settlement_started.load(Ordering::Acquire) {
            return Err(err("NATIVE_STATIC_STOP_PENDING"));
        }
        current()?;
        self.rejoin_saved()?;
        let cancelled = self.peer.with_cancellation(|cancellation| {
            active.cancel(cancellation, original_group, &commit, current)
        })?;
        retain(Outcome::Cancelled(cancelled))
    }
}

fn hold_until_worker_returned(child: &mut OwnedChild) {
    child.0.stdin.take();
    let group = child.0.id();
    let _ = stop_detail_child(&mut child.0);
    // The actively owned process and Session stay here while group return is
    // uncertain. After the first bounded drain only observe; no new signals.
    loop {
        if matches!(child.0.try_wait(), Ok(Some(_))) && owned_child_group_absent(group) {
            return;
        }
        thread::sleep(Duration::from_millis(100));
    }
}

impl Owner {
    pub(crate) fn generation(&self) -> &str {
        &self.scope.runtime_generation
    }

    pub(crate) fn matches_job(&self, job_id: &str) -> bool {
        self.scope.job_id.as_deref() == Some(job_id)
    }

    #[cfg(test)]
    pub(crate) fn viewer_route_fixture() -> Self {
        let scope = Selector {
            kind: super::ordinary_wire::Kind::OrdinaryStaticShadowV1,
            attempt_id: Uuid::new_v4().to_string(),
            runtime_generation: Uuid::new_v4().to_string(),
            job_id: Some(Uuid::new_v4().to_string()),
        };
        Self {
            peer: Peer::new(scope.clone(), Instant::now() + Duration::from_secs(30)).unwrap(),
            scope,
            gate: Arc::new(Mutex::new(())),
            settlement_started: Arc::new(AtomicBool::new(false)),
        }
    }

    pub(crate) fn publish_return(&self, publish: impl FnOnce() -> Result<()>) -> Result<()> {
        let _commit = self.gate.lock().map_err(|_| bad())?;
        publish()
    }

    pub(crate) fn pending_return(&self, selector: &Selector) -> Result<serde_json::Value> {
        if selector != &self.scope {
            return Err(err("NATIVE_STATIC_STOP_PENDING"));
        }
        self.peer.check()?;
        Ok(serde_json::json!({
            "format": 2,
            "ordinaryBake": self.scope,
            "capture": {"kind": "pending"},
        }))
    }

    pub(crate) fn capture(
        &self,
        selector: &Selector,
        capture: Capture,
    ) -> Result<serde_json::Value> {
        self.peer.capture(selector, capture)
    }

    pub(crate) fn read_returned_capture(
        &self,
        completed: &Completed,
        controller: &InstallationController,
        token: &str,
        selector: &Selector,
        current: &impl Fn() -> Result<()>,
    ) -> Result<serde_json::Value> {
        completed.returned_capture(controller, token, &self.peer, selector, current)
    }

    pub(crate) fn cancel(
        &self,
        selector: &Selector,
        current: &impl Fn() -> Result<()>,
    ) -> Result<()> {
        let _commit = self.gate.lock().map_err(|_| bad())?;
        current()?;
        if self.settlement_started() {
            return Err(err("NATIVE_STATIC_STOP_PENDING"));
        }
        self.peer.cancel(selector)
    }

    pub(crate) fn settlement_started(&self) -> bool {
        self.settlement_started.load(Ordering::Acquire)
    }

    pub(crate) fn matches(&self, selector: &Selector) -> bool {
        self.scope.kind == selector.kind
            && self.scope.attempt_id == selector.attempt_id
            && self.scope.runtime_generation == selector.runtime_generation
            && selector
                .job_id
                .as_ref()
                .is_none_or(|job| self.scope.job_id.as_ref() == Some(job))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::installations::native_static_export::ordinary_wire::Kind;
    use serde_json::json;

    #[test]
    fn ordinary_returning_offer_keeps_original_full_scope_and_deadline() {
        let scope = Selector {
            kind: Kind::OrdinaryStaticShadowV1,
            attempt_id: Uuid::new_v4().to_string(),
            runtime_generation: Uuid::new_v4().to_string(),
            job_id: Some(Uuid::new_v4().to_string()),
        };
        let owner = |deadline| Owner {
            scope: scope.clone(),
            peer: Peer::new(scope.clone(), deadline).unwrap(),
            gate: Arc::new(Mutex::new(())),
            settlement_started: Arc::new(AtomicBool::new(false)),
        };
        let active = owner(Instant::now() + Duration::from_secs(30));
        assert_eq!(
            active.pending_return(&scope).unwrap(),
            json!({"format":2, "ordinaryBake":scope, "capture":{"kind":"pending"}})
        );
        let mut stale = scope.clone();
        stale.job_id = None;
        assert!(active.pending_return(&stale).is_err());
        stale.job_id = Some(Uuid::new_v4().to_string());
        assert!(active.pending_return(&stale).is_err());
        assert!(owner(Instant::now()).pending_return(&scope).is_err());
        active.cancel(&scope, &|| Ok(())).unwrap();
        assert!(active.pending_return(&scope).is_err());
    }
}
