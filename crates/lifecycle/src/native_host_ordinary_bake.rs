// SPDX-License-Identifier: Apache-2.0
//! The ordinary Host owns the selected Bake attempt and its Runtime Session.
use super::{
    Arc, Host, InstallationController, Mutex, PathBuf, Result, SessionLease, State, Value, err,
    thread,
};
use crate::installations::native_static_export::{
    Input,
    ordinary_run::{Outcome, Owner, Work},
    ordinary_wire::{Capture, Followup, Selector},
};
use std::path::Path;

fn unavailable() -> crate::LifecycleError {
    err("NATIVE_ORDINARY_BAKE_UNAVAILABLE")
}

fn held() -> crate::LifecycleError {
    err("NATIVE_STATIC_STOP_PENDING")
}

enum Phase {
    Running,
    Held,
    Returned(Outcome),
}

pub(super) struct Job {
    token: String,
    root: PathBuf,
    owner: Owner,
    admitted: Value,
    phase: Arc<Mutex<Phase>>,
    worker: Option<thread::JoinHandle<()>>,
}

fn check_owner(
    controller: &InstallationController,
    state: &Mutex<State>,
    token: &str,
    root: &Path,
    generation: &str,
) -> Result<()> {
    controller.with_current(token, |service| {
        if service.root.as_path() != root {
            return Err(held());
        }
        Ok(())
    })?;
    let shared = state.lock().map_err(|_| held())?;
    if shared.root.as_deref() != Some(root)
        || shared.busy
        || shared.stop_requested
        || shared.selected_oex
        || shared.detail_closing
        || shared.error.is_some()
        || !shared.runtime.as_ref().is_some_and(|runtime| {
            runtime.state == "ready"
                && runtime.readiness.ready
                && runtime.error_code.is_none()
                && runtime.failure_code.is_none()
                && runtime.job_id.as_deref() == Some(generation)
        })
    {
        return Err(held());
    }
    Ok(())
}

impl Job {
    pub(super) fn shutdown(&mut self) -> bool {
        if let Some(worker) = self.worker.take()
            && worker.join().is_err()
        {
            return false;
        }
        self.phase
            .lock()
            .is_ok_and(|phase| matches!(*phase, Phase::Returned(_)))
    }

    fn retired(&self) -> bool {
        self.worker
            .as_ref()
            .is_none_or(thread::JoinHandle::is_finished)
            && self
                .phase
                .lock()
                .is_ok_and(|phase| matches!(*phase, Phase::Returned(_)))
    }
}

impl Host {
    pub(super) fn start_ordinary_bake(&mut self, token: &str, input: Input) -> Result<Value> {
        let root = self.selected(token)?;
        if self.exporter.active()
            || self.hoster.active()
            || self.static_viewer.is_some()
            || self
                .ordinary_bake
                .as_ref()
                .is_some_and(|job| !job.retired())
        {
            return Err(held());
        }
        let request = input.ordinary_bake.as_ref().ok_or_else(unavailable)?;
        check_owner(
            &self.controller,
            &self.state,
            token,
            &root,
            &request.runtime_generation,
        )?;
        let session = self
            .state
            .lock()
            .map_err(|_| held())?
            .session
            .take()
            .ok_or_else(unavailable)?;
        let mut lease = SessionLease {
            shared: self.state.clone(),
            session: Some(session),
        };
        // Host::handle has exclusive access while admitting the attempt. The
        // disjoint active record then fences later competing Host requests,
        // and the original Session is lent without changing the Ready reply.
        let (work, owner) = Work::admit(
            self.controller.clone(),
            token.into(),
            input,
            lease.session.as_mut().ok_or_else(held)?,
        )?;
        let admitted = work.admitted_reply()?;
        let phase = Arc::new(Mutex::new(Phase::Running));
        let worker_phase = phase.clone();
        let controller = self.controller.clone();
        let shared = self.state.clone();
        let worker_token = token.to_owned();
        let worker_root = root.clone();
        let generation = owner.generation().to_owned();
        let worker = thread::Builder::new()
            .name("ordinary-bake".into())
            .spawn(move || {
                let current = || {
                    check_owner(
                        &controller,
                        &shared,
                        &worker_token,
                        &worker_root,
                        &generation,
                    )
                };
                let run = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
                    work.run(
                        lease.session.as_mut().ok_or_else(held)?,
                        &current,
                        |outcome| {
                            *worker_phase.lock().map_err(|_| held())? = Phase::Returned(outcome);
                            Ok(())
                        },
                    )
                }));
                if !matches!(run, Ok(Ok(())))
                    && let Ok(mut phase) = worker_phase.lock()
                    && matches!(*phase, Phase::Running)
                {
                    *phase = Phase::Held;
                }
                // Return the same original Runtime after owned Worker return.
                drop(lease);
            })
            .map_err(|_| held())?;
        self.ordinary_bake = Some(Job {
            token: token.into(),
            root,
            owner,
            admitted: admitted.clone(),
            phase,
            worker: Some(worker),
        });
        Ok(admitted)
    }

    pub(super) fn follow_ordinary_bake(&self, token: &str, followup: Followup) -> Result<Value> {
        let job = self
            .ordinary_bake
            .as_ref()
            .filter(|job| job.token == token)
            .ok_or_else(held)?;
        let selector: Selector = match &followup {
            Followup::Status(selector)
            | Followup::Cancel(selector)
            | Followup::Capture(selector, _) => selector.clone(),
        };
        let current = || {
            check_owner(
                &self.controller,
                &self.state,
                token,
                &job.root,
                job.owner.generation(),
            )
        };
        current()?;
        if !job.owner.matches(&selector) {
            return Err(held());
        }
        match followup {
            Followup::Status(_) => {
                let phase = job.phase.lock().map_err(|_| held())?;
                match &*phase {
                    Phase::Running => Ok(job.admitted.clone()),
                    Phase::Held => Err(held()),
                    Phase::Returned(Outcome::Completed(completed)) => {
                        completed.status(&self.controller, token, &selector, &current)
                    }
                    Phase::Returned(Outcome::Cancelled(cancelled)) => {
                        cancelled.status(&self.controller, token, &current)
                    }
                }
            }
            Followup::Capture(_, capture) => {
                let phase = job.phase.lock().map_err(|_| held())?;
                match &*phase {
                    Phase::Running => job.owner.capture(&selector, capture),
                    Phase::Returned(Outcome::Completed(completed))
                        if matches!(capture, Capture::Offer) =>
                    {
                        job.owner.read_returned_capture(
                            completed,
                            &self.controller,
                            token,
                            &selector,
                            &current,
                        )
                    }
                    _ => Err(held()),
                }
            }
            Followup::Cancel(_) => {
                job.owner.cancel(&selector, &|| {
                    current()?;
                    if !matches!(*job.phase.lock().map_err(|_| held())?, Phase::Running) {
                        return Err(held());
                    }
                    Ok(())
                })?;
                Ok(job.admitted.clone())
            }
        }
    }
}
