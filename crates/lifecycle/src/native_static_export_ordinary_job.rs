// SPDX-License-Identifier: Apache-2.0
//! One original App peer supplies capture; one original Worker consumes it.
use super::{
    Arc, AtomicBool, Instant, Mutex, Ordering, Receipt, Result, err,
    ordinary_capture::{Cancellation, Credit, Rasters},
    ordinary_wire::{Capture, Selector, Settled, Source},
    ordinary_worker::{Observer, Owner},
};
use base64::{Engine as _, engine::general_purpose::STANDARD};
use serde_json::{Value, json};
use std::{
    sync::{Condvar, MutexGuard},
    time::Duration,
};

fn held() -> crate::LifecycleError {
    err("NATIVE_STATIC_STOP_PENDING")
}

enum Phase {
    Starting,
    Offer {
        base: String,
        result: Value,
        exposed: bool,
    },
    AppReturned {
        base: String,
    },
    ObserverReturned {
        base: String,
    },
    Settled {
        base: String,
        metadata: Option<Settled>,
    },
    Rasters(Rasters),
}

struct State {
    phase: Phase,
    cancellation: Cancellation,
}

#[derive(Clone)]
pub(super) struct Peer {
    current: Selector,
    state: Arc<(Mutex<State>, Condvar)>,
    cancelled: Arc<AtomicBool>,
    deadline: Instant,
}

impl Peer {
    // The Host owns this peer under the already authenticated selection. Every
    // caller must rejoin that selection and original Session before accessing it.
    pub(super) fn new(current: Selector, deadline: Instant) -> Result<Self> {
        Ok(Self {
            state: Arc::new((
                Mutex::new(State {
                    phase: Phase::Starting,
                    cancellation: Cancellation::new(current.clone())?,
                }),
                Condvar::new(),
            )),
            cancelled: Arc::new(AtomicBool::new(false)),
            current,
            deadline,
        })
    }

    pub(super) fn cancelled(&self) -> &AtomicBool {
        &self.cancelled
    }

    pub(super) fn check(&self) -> Result<()> {
        if self.cancelled.load(Ordering::Acquire) || Instant::now() >= self.deadline {
            return Err(held());
        }
        Ok(())
    }

    fn lock(&self) -> Result<MutexGuard<'_, State>> {
        self.state.0.lock().map_err(|_| held())
    }

    fn wait<T>(&self, transition: impl Fn(&mut Phase) -> Result<Option<T>>) -> Result<T> {
        let mut state = self.lock()?;
        loop {
            self.check()?;
            if let Some(value) = transition(&mut state.phase)? {
                return Ok(value);
            }
            let remaining = self.deadline.saturating_duration_since(Instant::now());
            (state, _) = self
                .state
                .1
                .wait_timeout(state, remaining.min(Duration::from_millis(100)))
                .map_err(|_| held())?;
        }
    }

    pub(super) fn capture(&self, selector: &Selector, capture: Capture) -> Result<Value> {
        if selector != &self.current {
            return Err(held());
        }
        self.check()?;
        let mut state = self.lock()?;
        self.check()?;
        let State {
            phase,
            cancellation,
        } = &mut *state;
        let response = match capture {
            Capture::Offer => match phase {
                Phase::Offer {
                    base,
                    result,
                    exposed,
                } => {
                    if !*exposed {
                        cancellation.issue_observer(base.clone())?;
                        *exposed = true;
                    }
                    result.clone()
                }
                Phase::ObserverReturned { base } => {
                    json!({"kind":"observer-retired","baseManifestSha256":base})
                }
                Phase::Rasters(rasters) => {
                    serde_json::to_value(rasters.offer()?).map_err(|_| held())?
                }
                _ => json!({"kind":"pending"}),
            },
            Capture::RetireObserver {
                base_manifest_sha256,
            } => {
                if !matches!(phase, Phase::Offer { base, exposed: true, .. } if base == &base_manifest_sha256)
                {
                    return Err(held());
                }
                cancellation.accept_app_return(selector, &base_manifest_sha256)?;
                *phase = Phase::AppReturned {
                    base: base_manifest_sha256,
                };
                json!({"kind":"pending"})
            }
            Capture::Settled(metadata) => {
                if !matches!(phase, Phase::ObserverReturned { base } if base == &metadata.base_manifest_sha256)
                {
                    return Err(held());
                }
                *phase = Phase::Settled {
                    base: metadata.base_manifest_sha256.clone(),
                    metadata: Some(metadata),
                };
                json!({"kind":"pending"})
            }
            Capture::RasterChunk {
                base_manifest_sha256,
                index,
                offset,
                mut data,
            } => {
                let accepted = if let Phase::Rasters(rasters) = phase {
                    rasters.accept(
                        &base_manifest_sha256,
                        index as usize,
                        usize::try_from(offset).map_err(|_| held())?,
                        &data,
                    )
                } else {
                    Err(held())
                };
                data.fill(0);
                accepted?;
                json!({"kind":"pending"})
            }
        };
        self.state.1.notify_all();
        Ok(json!({"format":2,"ordinaryBake":self.current,"capture":response}))
    }

    /// Called only under the controller's commit gate for this exact job.
    pub(super) fn cancel(&self, selector: &Selector) -> Result<()> {
        let mut state = self.lock()?;
        state.cancellation.request(selector)?;
        self.cancelled.store(true, Ordering::Release);
        self.state.1.notify_all();
        Ok(())
    }

    pub(super) fn returned_capture(&self, selector: &Selector, base: &str) -> Result<Value> {
        if selector != &self.current {
            return Err(held());
        }
        let state = self.lock()?;
        self.check()?;
        if !matches!(&state.phase, Phase::Rasters(rasters) if rasters.has_returned(base)) {
            return Err(held());
        }
        Ok(json!({
            "format": 2, "ordinaryBake": self.current,
            "capture": {"kind": "capture-returned", "baseManifestSha256": base}
        }))
    }

    pub(super) fn with_cancellation<T>(
        &self,
        inspect: impl FnOnce(&Cancellation) -> Result<T>,
    ) -> Result<T> {
        inspect(&self.lock()?.cancellation)
    }
}

pub(super) struct WorkerOwner<'a, Stage, Settle> {
    pub(super) peer: &'a Peer,
    pub(super) persist: Stage,
    pub(super) settle: Settle,
    raster_roster: Option<(String, Vec<super::ordinary_wire::Raster>)>,
}

impl<'a, Stage, Settle> WorkerOwner<'a, Stage, Settle> {
    pub(super) fn new(peer: &'a Peer, persist: Stage, settle: Settle) -> Self {
        Self {
            peer,
            persist,
            settle,
            raster_roster: None,
        }
    }
}

impl<Stage, Settle> Owner for WorkerOwner<'_, Stage, Settle>
where
    Stage: FnMut(&Receipt) -> Result<()>,
    Settle: FnMut(&Receipt, &Source, &str, Instant) -> Result<()>,
{
    fn offer_and_wait_for_app_return(&mut self, observer: Observer<'_>) -> Result<()> {
        {
            let mut state = self.peer.lock()?;
            self.peer.check()?;
            if !matches!(state.phase, Phase::Starting) {
                return Err(held());
            }
            state.phase = Phase::Offer {
                base: observer.base_sha256.into(),
                exposed: false,
                result: json!({"kind":"observe","baseManifestSha256":observer.base_sha256,
                    "source":observer.source,"origin":observer.origin,"cookie":observer.cookie,
                    "planBytes":observer.plan.len(),"planSha256":observer.plan_sha256,"planBase64":STANDARD.encode(observer.plan)}),
            };
        }
        self.peer.wait(|phase| {
            Ok(
                matches!(phase, Phase::AppReturned { base } if base == observer.base_sha256)
                    .then_some(()),
            )
        })
    }

    fn observer_returned(&mut self, original_base: &str) -> Result<Settled> {
        {
            let mut state = self.peer.lock()?;
            self.peer.check()?;
            if !matches!(&state.phase, Phase::AppReturned { base } if base == original_base) {
                return Err(held());
            }
            state.phase = Phase::ObserverReturned {
                base: original_base.into(),
            };
        }
        let metadata = self.peer.wait(|phase| match phase {
            Phase::Settled { base, metadata } if base == original_base => {
                Ok(Some(metadata.take().ok_or_else(held)?))
            }
            _ => Ok(None),
        })?;
        self.raster_roster = Some((original_base.into(), metadata.captures.clone()));
        Ok(metadata)
    }

    fn next_verified_raster(&mut self, expected_index: usize) -> Result<Vec<u8>> {
        if let Some((base, rows)) = self.raster_roster.take() {
            let mut state = self.peer.lock()?;
            self.peer.check()?;
            if expected_index != 0
                || !matches!(&state.phase, Phase::Settled { base: settled, metadata: None } if settled == &base)
            {
                return Err(held());
            }
            state.phase = Phase::Rasters(Rasters::new(base, rows)?);
        }
        self.peer.wait(|phase| {
            let Phase::Rasters(rasters) = phase else {
                return Err(held());
            };
            match rasters.take_verified() {
                Some((index, data)) if index == expected_index => Ok(Some(data)),
                Some((_, mut data)) => {
                    data.fill(0);
                    Err(held())
                }
                None => Ok(None),
            }
        })
    }

    fn raster_written(&mut self, index: usize) -> Result<()> {
        let mut state = self.peer.lock()?;
        self.peer.check()?;
        let Phase::Rasters(rasters) = &mut state.phase else {
            return Err(held());
        };
        rasters.worker_write_returned(index)
    }

    fn persist_verified_staging(&mut self, receipt: &Receipt) -> Result<()> {
        (self.persist)(receipt)
    }

    fn settle_original_session(
        &mut self,
        receipt: &Receipt,
        source: &Source,
        reservation: &str,
        deadline: Instant,
    ) -> Result<()> {
        (self.settle)(receipt, source, reservation, deadline)
    }
}
