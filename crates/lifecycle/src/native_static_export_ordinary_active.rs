// SPDX-License-Identifier: Apache-2.0
//! Durable ownership of the original ordinary Worker and its private stage.
use super::{
    Arc, Command, CommandExt, DetailCleanup, DetailJournal, DetailMode, DetailStage, DetailStamp,
    DirectoryIdentity, DirectoryPin, InstallationController, OsStr, OwnedChild, Receipt, Result,
    Status, Stdio, bad, detail_directory_names, detail_stat_at, digest, fs, hash_valid,
    installation_backup, open_detail_at,
    ordinary_capture::Cancellation,
    ordinary_output::{Completed, Promotion},
    ordinary_wire::Selector,
    owned_child_group_absent, profile_lock, remove_detail_stage, spawn_detail_child,
    unlink_exact_detail, verify_and_sync_detail_file, write_json, write_private_new,
};
use crate::native_payload::OrdinaryBakeResources;
use serde::{Deserialize, Serialize};
use std::sync::MutexGuard;

const RECORD_LIMIT: usize = 65_536;

#[derive(Clone, Deserialize, Serialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Record {
    version: u8,
    selector: Selector,
    runtime_manifest_sha256: String,
    status: Status,
    stage: Option<DetailJournal>,
    launch_attempted: bool,
}

impl Record {
    fn validate(&self, owner: &(String, String, String)) -> Result<()> {
        let status = &self.status;
        if self.version != 1
            || !self.selector.valid(true)
            || self.selector.job_id.as_deref() != Some(status.job_id.as_str())
            || !hash_valid(&self.runtime_manifest_sha256)
            || !status.output.is_absolute()
            || status.output.file_name().is_none()
            || status.output_parent_identity.is_none()
            || status.format != 1
            || status.state != "running"
            || status.private_editor
            || status.room_indirect.is_some()
            || status.room_indirect_binding.is_some()
            || status.receipt.is_some()
            || status.error_code.is_some()
            || (self.launch_attempted && self.stage.is_none())
            || !hash_valid(&status.revision_sha256)
            || !super::uuid(&status.publication_id)
            || (
                &status.workspace_id,
                &status.tenant_id,
                &status.principal_id,
            ) != (&owner.0, &owner.1, &owner.2)
        {
            return Err(bad());
        }
        if let Some(stage) = &self.stage {
            stage.validate(owner)?;
            if stage.status != self.status
                || stage.runtime_generation != self.selector.runtime_generation
                || Some(stage.parent) != status.output_parent_identity
                || stage.cleanup.is_some()
                || (stage.manifest_sha256.is_some() && stage.child_group.is_none())
                || (stage.child_group.is_some() && !self.launch_attempted)
            {
                return Err(bad());
            }
        }
        Ok(())
    }
}

fn active_name(installation_root: &std::path::Path) -> String {
    format!(
        "native-ordinary-bake-active-{}.json",
        digest(installation_root.as_os_str().as_encoded_bytes())
    )
}

fn with_location<T>(
    controller: &InstallationController,
    token: &str,
    access: impl FnOnce(&std::path::Path, &str, &(String, String, String)) -> Result<T>,
) -> Result<T> {
    controller.with_current(token, |service| {
        let profile = controller.profile.as_ref().ok_or_else(bad)?;
        let _lock = profile_lock(profile)?;
        let name = active_name(&service.root);
        access(&profile.root, &name, &service.personal_identity()?)
    })
}

fn observe(
    root: &std::path::Path,
    name: &str,
    owner: &(String, String, String),
) -> Result<Option<Record>> {
    match fs::symlink_metadata(root.join(name)) {
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => Ok(None),
        Err(_) => Err(bad()),
        Ok(_) => {
            let raw = installation_backup::source_bytes(root, name, RECORD_LIMIT as u64, true)?;
            let record: Record = serde_json::from_slice(&raw).map_err(|_| bad())?;
            record.validate(owner)?;
            Ok(Some(record))
        }
    }
}

/// Retained ordinary records have their own namespace. A previous hold after
/// a crash stays held and cannot begin a second Worker or recover as Detail.
pub(super) fn held(controller: &InstallationController, token: &str) -> Result<bool> {
    let Some(profile) = &controller.profile else {
        return Ok(false);
    };
    let exists = {
        let current = controller.current.try_read().map_err(|_| bad())?;
        if current.token != token {
            return Ok(false);
        }
        let name = active_name(&current.path);
        match fs::symlink_metadata(profile.root.join(name)) {
            Ok(_) => true,
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => false,
            Err(_) => return Err(bad()),
        }
    };
    if !exists {
        return Ok(false);
    }
    with_location(controller, token, |root, name, owner| {
        Ok(observe(root, name, owner)?.is_some())
    })
}

pub(super) struct Active {
    controller: Arc<InstallationController>,
    token: String,
    profile: DirectoryPin,
    record: Record,
    launch_spent: bool,
}

pub(super) enum Launch {
    Started(OwnedChild, Box<DetailJournal>),
    Unrecorded(OwnedChild, crate::LifecycleError),
}

#[derive(Serialize)]
pub(crate) struct Cancelled {
    record: Record,
    reply: serde_json::Value,
}

impl Cancelled {
    fn terminal_name(&self) -> String {
        format!(
            "native-ordinary-bake-cancelled-{}.json",
            self.record.status.job_id
        )
    }

    fn check_absence(&self) -> Result<()> {
        let parent = super::pinned_output_parent(&self.record.status)?.ok_or_else(bad)?;
        let directory = parent.try_clone_file()?;
        let leaf = self.record.status.output.file_name().ok_or_else(bad)?;
        if detail_stat_at(&directory, leaf)?.is_some() {
            return Err(bad());
        }
        let wrapper_name = format!(".exhibitos-detail-{}", self.record.status.job_id);
        let wrapper_name = OsStr::new(&wrapper_name);
        if detail_stat_at(&directory, wrapper_name)?.is_some() {
            let stage = self.record.stage.as_ref().ok_or_else(bad)?;
            let wrapper =
                open_detail_at(&directory, wrapper_name, libc::O_RDONLY | libc::O_DIRECTORY)?;
            super::check_private_detail_directory(&wrapper)?;
            if DirectoryIdentity::read(&wrapper)? != stage.wrapper {
                return Err(bad());
            }
            detail_directory_names(&wrapper, 0)?;
        }
        parent.check()?;
        if detail_stat_at(&directory, leaf)?.is_some() {
            return Err(bad());
        }
        Ok(())
    }

    pub(crate) fn status(
        &self,
        controller: &InstallationController,
        token: &str,
        current: &impl Fn() -> Result<()>,
    ) -> Result<serde_json::Value> {
        current()?;
        with_location(controller, token, |root, _, owner| {
            self.record.validate(owner)?;
            let expected = serde_json::to_vec(self).map_err(|_| bad())?;
            if installation_backup::source_bytes(
                root,
                &self.terminal_name(),
                RECORD_LIMIT as u64,
                true,
            )? != expected
            {
                return Err(bad());
            }
            Ok(())
        })?;
        self.check_absence()?;
        current()?;
        Ok(self.reply.clone())
    }
}

impl Active {
    /// The caller has already checked ordinary Session admission and the saved
    /// document. Record the attempt before creating its stage or preparing API
    /// authority.
    pub(super) fn create(
        controller: Arc<InstallationController>,
        token: String,
        selector: Selector,
        status: Status,
        runtime_manifest_sha256: String,
    ) -> Result<Self> {
        let (root, _, _) = controller.static_export_location(&token)?;
        let active = Self {
            controller,
            token,
            profile: DirectoryPin::open(&root)?,
            record: Record {
                version: 1,
                selector,
                runtime_manifest_sha256,
                status,
                stage: None,
                launch_attempted: false,
            },
            launch_spent: false,
        };
        active.store(&active.record, true)?;
        Ok(active)
    }

    fn store(&self, next: &Record, create: bool) -> Result<()> {
        with_location(&self.controller, &self.token, |root, name, owner| {
            self.profile.check_path(root)?;
            next.validate(owner)?;
            let bytes = serde_json::to_vec(next).map_err(|_| bad())?;
            if bytes.len() > RECORD_LIMIT {
                return Err(bad());
            }
            if create {
                write_private_new(root, name, &bytes, RECORD_LIMIT)?;
            } else {
                let previous = serde_json::to_vec(&self.record).map_err(|_| bad())?;
                if installation_backup::source_bytes(root, name, RECORD_LIMIT as u64, true)?
                    != previous
                {
                    return Err(bad());
                }
                write_json(root, name, next)?;
            }
            self.profile
                .try_clone_file()?
                .sync_all()
                .map_err(|_| bad())?;
            if installation_backup::source_bytes(root, name, RECORD_LIMIT as u64, true)? != bytes {
                return Err(bad());
            }
            self.profile.check()
        })
    }

    fn update_stage(&mut self, stage: DetailJournal) -> Result<()> {
        let mut next = self.record.clone();
        next.stage = Some(stage);
        self.store(&next, false)?;
        self.record = next;
        Ok(())
    }

    fn check(&self) -> Result<()> {
        with_location(&self.controller, &self.token, |root, name, owner| {
            self.profile.check_path(root)?;
            let current = observe(root, name, owner)?.ok_or_else(bad)?;
            if serde_json::to_vec(&current).map_err(|_| bad())?
                != serde_json::to_vec(&self.record).map_err(|_| bad())?
            {
                return Err(bad());
            }
            self.profile.check()
        })
    }

    pub(super) fn create_stage(
        &mut self,
        current: &impl Fn() -> Result<()>,
    ) -> Result<DetailStage> {
        current()?;
        if self.record.stage.is_some() {
            return Err(bad());
        }
        self.check()?;
        let parent = super::pinned_output_parent(&self.record.status)?.ok_or_else(bad)?;
        let stage = DetailStage::create_in_parent(&self.record.status, parent)?;
        let journal = DetailJournal {
            // Only the shared physical witness. This journal is never written
            // or read through the Detail namespace or its recovery commands.
            mode: DetailMode::NativeDetailV1,
            status: self.record.status.clone(),
            runtime_generation: self.record.selector.runtime_generation.clone(),
            parent: DirectoryIdentity::read(&stage.parent_file)?,
            wrapper: DirectoryIdentity::read(&stage.wrapper)?,
            stage: DirectoryIdentity::read(&stage.directory)?,
            destination_basename: self
                .record
                .status
                .output
                .file_name()
                .and_then(OsStr::to_str)
                .ok_or_else(bad)?
                .into(),
            manifest_sha256: None,
            child_group: None,
            child_returned: false,
            cleanup: None,
        };
        stage.check(&journal)?;
        self.update_stage(journal)?;
        Ok(stage)
    }

    pub(super) fn launch_worker(
        &mut self,
        stage: &DetailStage,
        resources: &OrdinaryBakeResources,
        web_port: u16,
        current: &impl Fn() -> Result<()>,
    ) -> Result<Launch> {
        let mut journal = self.record.stage.clone().ok_or_else(bad)?;
        if self.launch_spent
            || self.record.launch_attempted
            || journal.child_group.is_some()
            || web_port < 1024
            || resources.manifest_sha256 != self.record.runtime_manifest_sha256
        {
            return Err(bad());
        }
        let origin = format!("http://127.0.0.1:{web_port}");
        let mut command = Command::new(&resources.node);
        command
            .arg(&resources.script)
            .arg(origin)
            .arg(&journal.status.publication_id)
            .arg(&resources.runtime)
            .args([".", "--native-ordinary-bake-v1"])
            .env_clear()
            .env("PATH", "/usr/bin:/bin:/usr/sbin:/sbin")
            .env("LANG", "en_US.UTF-8")
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .process_group(0);
        current()?;
        self.check()?;
        stage.check(&journal)?;
        // Consume this exact launch before the OS can see it. Even an
        // interrupted record or spawn cannot mint another attempt.
        self.launch_spent = true;
        let mut attempted = self.record.clone();
        attempted.launch_attempted = true;
        self.store(&attempted, false)?;
        self.record = attempted;
        current()?;
        stage.check(&journal)?;
        let child = OwnedChild(spawn_detail_child(command, &stage.directory).map_err(|_| bad())?);
        journal.child_group = Some(child.0.id());
        // The Worker will wait on stdin. The original process group is durable
        // before any frame can authorize its different per-job effects.
        match self.update_stage(journal.clone()) {
            Ok(()) => Ok(Launch::Started(child, Box::new(journal))),
            Err(error) => Ok(Launch::Unrecorded(child, error)),
        }
    }

    pub(super) fn verified_staging(&mut self, receipt: &Receipt) -> Result<()> {
        let mut journal = self.record.stage.clone().ok_or_else(bad)?;
        if journal.child_returned
            || journal.child_group.is_none()
            || journal.manifest_sha256.is_some()
            || receipt.output != journal.status.output
            || receipt.publication_id != journal.status.publication_id
            || receipt.revision_sha256 != journal.status.revision_sha256
            || receipt.indirect_bake.is_some()
        {
            return Err(bad());
        }
        journal.manifest_sha256 = Some(receipt.manifest_sha256.clone());
        self.update_stage(journal)
    }

    pub(super) fn verified_journal(&self) -> Result<DetailJournal> {
        self.record
            .stage
            .clone()
            .filter(|stage| stage.manifest_sha256.is_some())
            .ok_or_else(bad)
    }

    pub(super) fn complete(
        mut self,
        promotion: Promotion,
        stage: &DetailStage,
        commit: &MutexGuard<'_, ()>,
        current: &impl Fn() -> Result<()>,
    ) -> Result<Completed> {
        let controller = self.controller.clone();
        let token = self.token.clone();
        let completed = promotion.commit(
            stage,
            &controller,
            &token,
            commit,
            |returned| {
                let mut witness = self.verified_journal()?;
                witness.child_returned = true;
                if serde_json::to_vec(&witness).map_err(|_| bad())?
                    != serde_json::to_vec(returned).map_err(|_| bad())?
                {
                    return Err(bad());
                }
                self.update_stage(witness)
            },
            current,
        )?;
        completed.recheck_durable(&controller, &token, current)?;
        self.retire_active()?;
        Ok(completed)
    }

    pub(super) fn cancel(
        mut self,
        cancellation: &Cancellation,
        returned_group: Option<u32>,
        _commit: &MutexGuard<'_, ()>,
        current: &impl Fn() -> Result<()>,
    ) -> Result<Cancelled> {
        current()?;
        self.check()?;
        if !cancellation.requested() || (self.launch_spent && !self.record.launch_attempted) {
            return Err(bad());
        }
        let reply = if let Some(mut stage) = self.record.stage.clone() {
            match (
                self.record.launch_attempted,
                stage.child_group,
                returned_group,
            ) {
                (true, Some(original), Some(returned))
                    if original == returned && owned_child_group_absent(original) =>
                {
                    stage.child_returned = true;
                    self.update_stage(stage.clone())?;
                }
                (false, None, None) => {}
                _ => return Err(bad()),
            }
            stage.cleanup = Some(DetailCleanup::Cancelled);
            remove_detail_stage(&stage)?;
            cancellation.cancelled_status(&stage, &DetailCleanup::Cancelled.status(&stage))?
        } else {
            if self.record.launch_attempted || returned_group.is_some() {
                return Err(bad());
            }
            let mut scope = self.record.selector.clone();
            scope.job_id = None;
            let mut status = serde_json::to_value(&self.record.status).map_err(|_| bad())?;
            status["format"] = serde_json::json!(2);
            status["ordinaryBake"] = serde_json::to_value(scope).map_err(|_| bad())?;
            status["state"] = serde_json::json!("cancelled");
            status["errorCode"] = serde_json::json!("NATIVE_STATIC_CANCELLED");
            status
        };
        let cancelled = Cancelled {
            record: self.record.clone(),
            reply,
        };
        cancelled.check_absence()?;
        current()?;
        with_location(&self.controller, &self.token, |root, _, owner| {
            self.profile.check_path(root)?;
            self.record.validate(owner)?;
            let bytes = serde_json::to_vec(&cancelled).map_err(|_| bad())?;
            write_private_new(root, &cancelled.terminal_name(), &bytes, RECORD_LIMIT)?;
            self.profile
                .try_clone_file()?
                .sync_all()
                .map_err(|_| bad())?;
            Ok(())
        })?;
        cancelled.status(&self.controller, &self.token, current)?;
        self.retire_active()?;
        Ok(cancelled)
    }

    fn retire_active(&self) -> Result<()> {
        with_location(&self.controller, &self.token, |root, name, owner| {
            self.profile.check_path(root)?;
            self.record.validate(owner)?;
            let directory = self.profile.try_clone_file()?;
            let held = open_detail_at(&directory, OsStr::new(name), libc::O_RDONLY)?;
            let stamp = DetailStamp::held(&held)?;
            let (bytes, _) = verify_and_sync_detail_file(
                &held,
                stamp,
                RECORD_LIMIT as u64,
                &|| Ok(()),
                &|_| Ok(()),
            )?;
            if bytes != serde_json::to_vec(&self.record).map_err(|_| bad())? {
                return Err(bad());
            }
            stamp.check_named(&directory, OsStr::new(name))?;
            unlink_exact_detail(&directory, OsStr::new(name), &held, false)?;
            if directory.sync_all().is_err() || self.profile.check().is_err() {
                let _ = write_private_new(root, name, &bytes, RECORD_LIMIT);
                return Err(bad());
            }
            Ok(())
        })
    }
}
