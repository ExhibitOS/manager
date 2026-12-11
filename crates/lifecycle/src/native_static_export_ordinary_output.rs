// SPDX-License-Identifier: Apache-2.0
//! Promotion and the private local Viewer handoff for a returned Bake.
use super::{
    DetailJournal, DetailStage, DetailStamp, DetailTree, DirectoryIdentity, DirectoryPin, File,
    InstallationController, Mutex, OsStr, Receipt, Result, bad, check_private_detail_directory,
    detail_stat_at, err, fs, installation_backup,
    ordinary_job::Peer,
    ordinary_wire::{Selector, Source},
    profile_lock, promoted_identity, write_private_new,
};
use serde::Serialize;

pub(super) struct Promotion {
    record: Terminal,
    tree: DetailTree,
    journal: DetailJournal,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct Terminal {
    version: u8,
    ordinary_bake: Selector,
    runtime_manifest_sha256: String,
    base_manifest_sha256: String,
    workspace_id: String,
    tenant_id: String,
    principal_id: String,
    output_parent_identity: DirectoryIdentity,
    root_identity: DirectoryIdentity,
    source: Source,
    receipt: Receipt,
}

pub(crate) struct Completed {
    record: Terminal,
    parent: DirectoryPin,
    output: DirectoryPin,
    tree: DetailTree,
}

impl Promotion {
    pub(super) fn from_returned(
        receipt: Receipt,
        tree: DetailTree,
        source: Source,
        base_manifest_sha256: String,
        runtime_manifest_sha256: String,
        selector: Selector,
        journal: &DetailJournal,
    ) -> Self {
        Self {
            record: Terminal {
                version: 1,
                ordinary_bake: selector,
                runtime_manifest_sha256,
                base_manifest_sha256,
                workspace_id: journal.status.workspace_id.clone(),
                tenant_id: journal.status.tenant_id.clone(),
                principal_id: journal.status.principal_id.clone(),
                output_parent_identity: journal.parent,
                root_identity: journal.stage,
                source,
                receipt,
            },
            tree,
            journal: journal.clone(),
        }
    }

    /// The caller persists the physically returned Worker on its original
    /// active record. A failed operation leaves that record for inspection.
    pub(super) fn commit(
        mut self,
        stage: &DetailStage,
        controller: &InstallationController,
        token: &str,
        gate: &Mutex<()>,
        persist_returned: impl FnOnce(&DetailJournal) -> Result<()>,
        current: &impl Fn() -> Result<()>,
    ) -> Result<Completed> {
        let _commit = gate.lock().map_err(|_| bad())?;
        current()?;
        self.journal.child_returned = true;
        stage.check(&self.journal)?;
        if DirectoryIdentity::read(&stage.wrapper)? != self.journal.wrapper {
            return Err(bad());
        }
        self.tree.recheck(&stage.directory, current)?;
        persist_returned(&self.journal)?;
        self.tree.recheck(&stage.directory, current)?;
        current()?;
        stage.promote(&self.journal)?;
        stage.sync_parents()?;

        let parent = DirectoryPin::open(self.record.receipt.output.parent().ok_or_else(bad)?)?;
        let parent_file = parent.try_clone_file()?;
        if DirectoryIdentity::read(&parent_file)? != self.journal.parent
            || detail_stat_at(&stage.wrapper, OsStr::new("output"))?.is_some()
            || !promoted_identity(&self.journal, &parent, &parent_file)?
        {
            return Err(bad());
        }
        let output = DirectoryPin::open(&self.record.receipt.output)?;
        let output_file = output.try_clone_file()?;
        // The rename may advance ctime of just this directory. Keep every
        // other attribute and every descendant stamp from Worker verification.
        let renamed = DetailStamp::held(&output_file)?;
        let original = DetailStamp {
            changed: renamed.changed,
            ..self.tree.stamp
        };
        if renamed != original {
            return Err(bad());
        }
        self.tree.stamp = renamed;
        let completed = Completed {
            record: self.record,
            parent,
            output,
            tree: self.tree,
        };
        completed.recheck(current)?;
        controller.record_ordinary_bake_completion(token, &completed.record)?;
        completed.recheck(current)?;
        Ok(completed)
    }
}

impl Terminal {
    fn status_reply(&self, selector: &Selector) -> Result<serde_json::Value> {
        let mut scope = self.ordinary_bake.clone();
        let job = scope.job_id.take().ok_or_else(bad)?;
        if !selector.valid(false)
            || selector
                .job_id
                .as_ref()
                .is_some_and(|expected| expected != &job)
            || selector.attempt_id != scope.attempt_id
            || selector.runtime_generation != scope.runtime_generation
            || selector.kind != scope.kind
        {
            return Err(bad());
        }
        let receipt = &self.receipt;
        Ok(serde_json::json!({
            "format": 2,
            "jobId": job,
            "workspaceId": self.workspace_id,
            "tenantId": self.tenant_id,
            "principalId": self.principal_id,
            "publicationId": receipt.publication_id,
            "revisionSha256": receipt.revision_sha256,
            "output": receipt.output,
            "outputParentIdentity": self.output_parent_identity,
            "state": "completed",
            "ordinaryBake": scope,
            "receipt": {
                "publicationId": receipt.publication_id,
                "revisionSha256": receipt.revision_sha256,
                "indexSha256": receipt.index_sha256,
                "manifestSha256": receipt.manifest_sha256,
                "files": receipt.files,
                "bytes": receipt.bytes,
                "output": receipt.output,
                "ordinaryBake": {
                    "kind": scope.kind,
                    "settlement": "complete",
                    "runtimeManifestSha256": self.runtime_manifest_sha256,
                    "baseManifestSha256": self.base_manifest_sha256,
                    "bodySha256": self.source.body_sha256,
                    "rootIdentity": {
                        "device": self.root_identity.device.to_string(),
                        "inode": self.root_identity.inode.to_string(),
                    },
                },
            },
        }))
    }
}

impl Completed {
    fn recheck(&self, current: &impl Fn() -> Result<()>) -> Result<()> {
        let parent = self.parent.try_clone_file()?;
        let output = self.output.try_clone_file()?;
        check_private_detail_directory(&output)?;
        if DirectoryIdentity::read(&parent)? != self.record.output_parent_identity
            || DirectoryIdentity::read(&output)? != self.record.root_identity
        {
            return Err(bad());
        }
        self.tree.recheck(&output, current)?;
        self.parent.check()?;
        self.output.check()
    }

    pub(super) fn recheck_durable(
        &self,
        controller: &InstallationController,
        token: &str,
        current: &impl Fn() -> Result<()>,
    ) -> Result<()> {
        current()?;
        controller.with_ordinary_bake_completion(token, &self.record, false)?;
        self.recheck(current)
    }

    pub(crate) fn status(
        &self,
        controller: &InstallationController,
        token: &str,
        selector: &Selector,
        current: &impl Fn() -> Result<()>,
    ) -> Result<serde_json::Value> {
        current()?;
        let result = self.record.status_reply(selector)?;
        self.recheck_durable(controller, token, current)?;
        Ok(result)
    }

    pub(super) fn returned_capture(
        &self,
        controller: &InstallationController,
        token: &str,
        peer: &Peer,
        selector: &Selector,
        current: &impl Fn() -> Result<()>,
    ) -> Result<serde_json::Value> {
        current()?;
        if selector != &self.record.ordinary_bake {
            return Err(bad());
        }
        self.recheck_durable(controller, token, current)?;
        peer.returned_capture(selector, &self.record.base_manifest_sha256)
    }

    /// Authorization comes from the live original owner and its stored result.
    /// The Worker completion is evidence for one exact job on that owner.
    pub(crate) fn viewer_input(
        &self,
        controller: &InstallationController,
        token: &str,
        job_id: &str,
        runtime_manifest: &str,
        current: &impl Fn() -> Result<()>,
    ) -> Result<(&Receipt, serde_json::Value)> {
        if self.record.ordinary_bake.job_id.as_deref() != Some(job_id)
            || self.record.runtime_manifest_sha256 != runtime_manifest
        {
            return Err(err("NATIVE_STATIC_VIEWER_RECEIPT_INVALID"));
        }
        self.recheck_durable(controller, token, current)?;
        let identity = self.record.root_identity;
        Ok((
            &self.record.receipt,
            serde_json::json!({
                "version": 1,
                "settlement": "complete",
                "rootIdentity": {"device": identity.device.to_string(), "inode": identity.inode.to_string()},
                "bodySha256": self.record.source.body_sha256,
            }),
        ))
    }
}

impl InstallationController {
    fn record_ordinary_bake_completion(&self, token: &str, record: &Terminal) -> Result<()> {
        self.with_ordinary_bake_completion(token, record, true)
    }

    fn with_ordinary_bake_completion(
        &self,
        token: &str,
        record: &Terminal,
        record_new: bool,
    ) -> Result<()> {
        self.with_current(token, |service| {
            let profile = self.profile.as_ref().ok_or_else(bad)?;
            let _lock = profile_lock(profile)?;
            let (workspace, tenant, principal) = service.personal_identity()?;
            if (&workspace, &tenant, &principal)
                != (
                    &record.workspace_id,
                    &record.tenant_id,
                    &record.principal_id,
                )
            {
                return Err(bad());
            }
            let job = record.ordinary_bake.job_id.as_deref().ok_or_else(bad)?;
            let name = format!("native-ordinary-bake-terminal-{job}.json");
            let parent = DirectoryPin::open(&profile.root)?;
            let bytes = serde_json::to_vec(record).map_err(|_| bad())?;
            // Write-once, in a namespace not consumed by public hosting,
            // generic export, or the pre-existing Detail recovery path.
            if record_new {
                let directory = parent.try_clone_file()?;
                write_private_new(&profile.root, &name, &bytes, 65_536)?;
                directory.sync_all().map_err(|_| bad())?;
            }
            if installation_backup::source_bytes(&profile.root, &name, 65_536, true)? != bytes {
                return Err(bad());
            }
            parent.check()
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::installations::native_static_export::{
        create_detail_directory, ordinary_wire::Kind,
    };
    use uuid::Uuid;

    #[test]
    fn ordinary_completed_output_rejects_replaced_root_and_revoked_owner() {
        let parent_path = std::env::temp_dir().join(format!("ordinary-output-{}", Uuid::new_v4()));
        fs::create_dir(&parent_path).unwrap();
        let parent_path = parent_path.canonicalize().unwrap();
        let parent = DirectoryPin::open(&parent_path).unwrap();
        let parent_file = parent.try_clone_file().unwrap();
        let name = OsStr::new("output");
        let directory = create_detail_directory(&parent_file, name).unwrap();
        let output_path = parent_path.join(name);
        let output = DirectoryPin::open(&output_path).unwrap();
        let publication_id = Uuid::new_v4().to_string();
        let source = Source {
            publication_id: publication_id.clone(),
            revision_sha256: "a".repeat(64),
            index_sha256: "b".repeat(64),
            body_sha256: "c".repeat(64),
        };
        let completed = Completed {
            record: Terminal {
                version: 1,
                ordinary_bake: Selector {
                    kind: Kind::OrdinaryStaticShadowV1,
                    attempt_id: Uuid::new_v4().to_string(),
                    runtime_generation: Uuid::new_v4().to_string(),
                    job_id: Some(Uuid::new_v4().to_string()),
                },
                runtime_manifest_sha256: "d".repeat(64),
                base_manifest_sha256: "f".repeat(64),
                workspace_id: Uuid::new_v4().to_string(),
                tenant_id: Uuid::new_v4().to_string(),
                principal_id: Uuid::new_v4().to_string(),
                output_parent_identity: DirectoryIdentity::read(&parent_file).unwrap(),
                root_identity: DirectoryIdentity::read(&directory).unwrap(),
                receipt: Receipt {
                    publication_id,
                    revision_sha256: source.revision_sha256.clone(),
                    index_sha256: source.index_sha256.clone(),
                    manifest_sha256: "e".repeat(64),
                    files: 1,
                    bytes: 42,
                    output: output_path.clone(),
                    indirect_bake: None,
                },
                source,
            },
            parent,
            output,
            tree: DetailTree {
                stamp: DetailStamp::held(&directory).unwrap(),
                entries: Default::default(),
            },
        };
        assert!(completed.recheck(&|| Ok(())).is_ok());
        let record = &completed.record;
        let mut selector = record.ordinary_bake.clone();
        let status = record.status_reply(&selector).unwrap();
        assert_eq!(status["jobId"].as_str(), selector.job_id.as_deref());
        assert!(status["ordinaryBake"].get("jobId").is_none());
        assert_eq!(
            status["receipt"]["ordinaryBake"]["baseManifestSha256"],
            record.base_manifest_sha256
        );
        selector.job_id = None;
        assert_eq!(record.status_reply(&selector).unwrap(), status);
        selector.attempt_id = Uuid::new_v4().to_string();
        assert!(record.status_reply(&selector).is_err());
        assert!(completed.recheck(&|| Err(bad())).is_err());
        fs::rename(&output_path, parent_path.join("original")).unwrap();
        create_detail_directory(&parent_file, name).unwrap();
        assert!(completed.recheck(&|| Ok(())).is_err());
        fs::remove_dir_all(parent_path).unwrap();
    }
}
