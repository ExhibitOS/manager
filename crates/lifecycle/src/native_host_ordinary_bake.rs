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
    Returning,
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

    fn worker_returned(&self) -> bool {
        self.worker
            .as_ref()
            .is_none_or(thread::JoinHandle::is_finished)
    }

    pub(super) fn retired(&self) -> bool {
        self.worker_returned()
            && self
                .phase
                .lock()
                .is_ok_and(|phase| matches!(*phase, Phase::Returned(_)))
    }

    fn status(
        &self,
        controller: &InstallationController,
        selector: &Selector,
        current: &impl Fn() -> Result<()>,
    ) -> Result<Value> {
        current()?;
        let phase = self.phase.lock().map_err(|_| held())?;
        match &*phase {
            Phase::Running | Phase::Returning => Ok(self.admitted.clone()),
            Phase::Held => Err(held()),
            Phase::Returned(_) if !self.worker_returned() => Ok(self.admitted.clone()),
            Phase::Returned(Outcome::Completed(completed)) => {
                completed.status(controller, &self.token, selector, current)
            }
            Phase::Returned(Outcome::Cancelled(cancelled)) => {
                cancelled.status(controller, &self.token, current)
            }
        }
    }
}

impl SessionLease {
    fn return_bake_session(&mut self, root: &Path, generation: &str) -> Result<()> {
        let ready = self.session.as_mut().ok_or_else(held)?.status()?;
        if ready.job_id.as_deref() != Some(generation)
            || ready.state != "ready"
            || !ready.readiness.ready
            || ready.error_code.is_some()
            || ready.failure_code.is_some()
        {
            return Err(held());
        }
        let mut state = self.shared.lock().map_err(|_| held())?;
        if state.root.as_deref() != Some(root)
            || state.session.is_some()
            || state.stop_requested
            || !state.runtime.as_ref().is_some_and(|before| {
                before.job_id == ready.job_id
                    && before.node_pid == ready.node_pid
                    && before.postgres_pid == ready.postgres_pid
                    && before.auxiliary_pid == ready.auxiliary_pid
                    && before.ports == ready.ports
            })
        {
            return Err(held());
        }
        state.runtime = Some(ready);
        state.session = self.session.take();
        Ok(())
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
        let worker_owner = owner.clone();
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
                let mut pending = None;
                let run = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
                    work.run(
                        lease.session.as_mut().ok_or_else(held)?,
                        &current,
                        |outcome| {
                            let mut phase = worker_phase.lock().map_err(|_| held())?;
                            if !matches!(*phase, Phase::Running) {
                                return Err(held());
                            }
                            pending = Some(outcome);
                            *phase = Phase::Returning;
                            Ok(())
                        },
                    )
                }));
                let published = matches!(run, Ok(Ok(())))
                    && worker_owner
                        .publish_return(|| {
                            current()?;
                            let outcome = pending.take().ok_or_else(held)?;
                            lease.return_bake_session(&worker_root, &generation)?;
                            let mut phase = worker_phase.lock().map_err(|_| held())?;
                            if !matches!(*phase, Phase::Returning) {
                                return Err(held());
                            }
                            *phase = Phase::Returned(outcome);
                            Ok(())
                        })
                        .is_ok();
                if !published && let Ok(mut phase) = worker_phase.lock() {
                    *phase = Phase::Held;
                }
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
            Followup::Status(_) => job.status(&self.controller, &selector, &current),
            Followup::Capture(_, capture) => {
                let phase = job.phase.lock().map_err(|_| held())?;
                match &*phase {
                    Phase::Running => job.owner.capture(&selector, capture),
                    Phase::Returning if matches!(capture, Capture::Offer) => {
                        job.owner.pending_return(&selector)
                    }
                    Phase::Returned(_)
                        if !job.worker_returned() && matches!(capture, Capture::Offer) =>
                    {
                        job.owner.pending_return(&selector)
                    }
                    Phase::Returned(Outcome::Completed(completed))
                        if job.worker_returned() && matches!(capture, Capture::Offer) =>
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
                if !selector.valid(true) {
                    return Err(held());
                }
                let decision = job.owner.cancel(&selector, &|| {
                    current()?;
                    if !matches!(*job.phase.lock().map_err(|_| held())?, Phase::Running) {
                        return Err(held());
                    }
                    Ok(())
                });
                if let Err(error) = decision {
                    let already_returning = matches!(
                        *job.phase.lock().map_err(|_| held())?,
                        Phase::Returning | Phase::Returned(_)
                    );
                    if !already_returning && !job.owner.settlement_started() {
                        return Err(error);
                    }
                }
                job.status(&self.controller, &selector, &current)
            }
        }
    }
}
