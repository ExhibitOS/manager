// SPDX-License-Identifier: Apache-2.0
//! Rejoin the same held ordinary source before the observer and final ACK.
use super::{
    BTreeMap, BTreeSet, DetailJournal, DetailNode, DetailStage, DetailTree, DirectoryIdentity,
    File, Manifest, OsStr, Receipt, Result, bad, digest, export_manifest, hash_valid,
    open_stage_entry,
    ordinary_wire::{Quality, Source},
    verify_and_sync_detail_file, verify_detail_stage, verify_detail_stage_with,
};
use serde::Deserialize;

const MANIFEST: &str = "static-export-manifest.json";
const INDEX: &str = "static-publication-index.json";
const SHADOW: &str = "local-static-shadow";
const CONTROL_LIMIT: u64 = 1024 * 1024;
const MANIFEST_LIMIT: u64 = 2 * CONTROL_LIMIT;
const MEMBER_LIMIT: u64 = 25 * CONTROL_LIMIT;
const OUTPUT_LIMIT: u64 = 512 * CONTROL_LIMIT;

pub(super) struct VerifiedBase {
    pub(super) receipt: Receipt,
    pub(super) source: Source,
    manifest: Manifest,
    tree: DetailTree,
    stage: DirectoryIdentity,
    job_id: String,
    runtime_generation: String,
}

impl VerifiedBase {
    fn check_stage(&self, stage: &DetailStage, journal: &DetailJournal) -> Result<()> {
        stage.check(journal)?;
        if self.stage != journal.stage
            || self.stage != DirectoryIdentity::read(&stage.directory)?
            || self.job_id != journal.status.job_id
            || self.runtime_generation != journal.runtime_generation
        {
            return Err(bad());
        }
        Ok(())
    }

    pub(super) fn recheck(
        &self,
        stage: &DetailStage,
        journal: &DetailJournal,
        check: &impl Fn() -> Result<()>,
    ) -> Result<()> {
        self.check_stage(stage, journal)?;
        self.tree.recheck(&stage.directory, check)?;
        self.check_stage(stage, journal)
    }
}

fn read_member(
    tree: &DetailTree,
    directory: &File,
    path: &[&str],
    limit: u64,
    check: &impl Fn() -> Result<()>,
) -> Result<(Vec<u8>, String)> {
    check()?;
    let (leaf, rest) = path.split_first().ok_or_else(bad)?;
    let name = OsStr::new(leaf);
    let entry = tree.entries.get(name).ok_or_else(bad)?;
    let (file, stamp) = open_stage_entry(directory, name)?;
    if stamp != entry.stamp() {
        return Err(bad());
    }
    let result = match entry {
        DetailNode::File(_) if rest.is_empty() => {
            verify_and_sync_detail_file(&file, stamp, limit, check, &|_| Ok(()))
        }
        DetailNode::Directory(child) if !rest.is_empty() => {
            read_member(child, &file, rest, limit, check)
        }
        _ => Err(bad()),
    }?;
    stamp.check_named(directory, name)?;
    Ok(result)
}

#[derive(Deserialize)]
struct Index {
    version: u32,
    publication: IndexPublication,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct IndexPublication {
    path: String,
    bytes: u64,
    mime: String,
    sha256: String,
}

#[derive(Deserialize)]
struct Body {
    publication: Published,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Published {
    id: String,
    revision_sha256: String,
    status: String,
}

pub(super) fn verify_base(
    stage: &DetailStage,
    journal: &DetailJournal,
    base_sha256: &str,
    offered: &Source,
    check: &impl Fn() -> Result<()>,
) -> Result<VerifiedBase> {
    if journal.status.private_editor
        || journal.status.room_indirect.is_some()
        || journal.status.room_indirect_binding.is_some()
    {
        return Err(bad());
    }
    let (receipt, tree) = verify_detail_stage(stage, journal, base_sha256, check)?;
    let (manifest_bytes, manifest_sha256) =
        read_member(&tree, &stage.directory, &[MANIFEST], MANIFEST_LIMIT, check)?;
    if manifest_sha256 != base_sha256 || receipt.bytes > OUTPUT_LIMIT {
        return Err(bad());
    }
    let manifest = export_manifest(&journal.status, &manifest_bytes)?;
    let (index_bytes, index_sha256) =
        read_member(&tree, &stage.directory, &[INDEX], CONTROL_LIMIT, check)?;
    let index: Index = serde_json::from_slice(&index_bytes).map_err(|_| bad())?;
    let index_entry = manifest
        .files
        .iter()
        .find(|row| row.path == INDEX)
        .ok_or_else(bad)?;
    let member = index.publication;
    if !(1..=4).contains(&index.version)
        || member.mime != "application/json"
        || !hash_valid(&member.sha256)
        || member.path != format!("data/{}.json", member.sha256)
        || index_entry.sha256 != index_sha256
        || index_entry.bytes != index_bytes.len() as u64
        || receipt.index_sha256 != index_sha256
    {
        return Err(bad());
    }
    let (body_bytes, body_sha256) = read_member(
        &tree,
        &stage.directory,
        &["data", &member.path[5..]],
        CONTROL_LIMIT,
        check,
    )?;
    let body_entry = manifest
        .files
        .iter()
        .find(|row| row.path == member.path)
        .ok_or_else(bad)?;
    let body: Body = serde_json::from_slice(&body_bytes).map_err(|_| bad())?;
    if body_sha256 != member.sha256
        || body_entry.sha256 != member.sha256
        || body_entry.bytes != member.bytes
        || member.bytes != body_bytes.len() as u64
        || body.publication.status != "published"
    {
        return Err(bad());
    }
    let source = Source {
        publication_id: body.publication.id,
        revision_sha256: body.publication.revision_sha256,
        index_sha256,
        body_sha256,
    };
    if &source != offered
        || source.publication_id != receipt.publication_id
        || source.revision_sha256 != receipt.revision_sha256
    {
        return Err(bad());
    }
    let base = VerifiedBase {
        receipt,
        source,
        manifest,
        tree,
        stage: journal.stage,
        job_id: journal.status.job_id.clone(),
        runtime_generation: journal.runtime_generation.clone(),
    };
    base.recheck(stage, journal, check)?;
    Ok(base)
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Descriptor {
    version: u32,
    source: Source,
    inventory_sha256: String,
    projection_policy_sha256: String,
    #[serde(default, deserialize_with = "super::ordinary_wire::present")]
    projection_math: Option<String>,
    variants: [Variant; 2],
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Variant {
    quality: Quality,
    projections: Vec<Projection>,
    #[serde(rename = "coverage")]
    _coverage: Vec<serde::de::IgnoredAny>,
}

#[derive(Deserialize)]
struct Projection {
    resource: Resource,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Resource {
    sha256: String,
    bytes: u64,
}

pub(super) fn verify_final(
    stage: &DetailStage,
    journal: &DetailJournal,
    base: &VerifiedBase,
    final_sha256: &str,
    inventory_sha256: &str,
    projection_policy_sha256: &str,
    check: &impl Fn() -> Result<()>,
) -> Result<(Receipt, DetailTree)> {
    base.check_stage(stage, journal)?;
    if final_sha256 == base.receipt.manifest_sha256
        || !hash_valid(inventory_sha256)
        || !hash_valid(projection_policy_sha256)
    {
        return Err(bad());
    }
    let mut companions = Vec::new();
    let (receipt, tree) = verify_detail_stage_with(stage, journal, final_sha256, check, |raw| {
        if raw.len() as u64 > MANIFEST_LIMIT {
            return Err(bad());
        }
        let final_manifest: Manifest = serde_json::from_slice(raw).map_err(|_| bad())?;
        if final_manifest.format != base.manifest.format
            || final_manifest.publication_id != base.source.publication_id
            || final_manifest.revision_sha256 != base.source.revision_sha256
            || final_manifest.index_sha256 != base.source.index_sha256
            || final_manifest.files.len() >= 20_000
            || !final_manifest.files.starts_with(&base.manifest.files)
        {
            return Err(bad());
        }
        for (index, row) in final_manifest.files[base.manifest.files.len()..]
            .iter()
            .enumerate()
        {
            let suffix = if index == 0 { "json" } else { "bin" };
            if !hash_valid(&row.sha256)
                || row.path != format!("{SHADOW}/{}.{suffix}", row.sha256)
                || !(1..=MEMBER_LIMIT).contains(&row.bytes)
            {
                return Err(bad());
            }
            companions.push((row.sha256.clone(), row.bytes));
        }
        if companions.len() < 2
            || companions[1..]
                .windows(2)
                .any(|pair| pair[0].0 >= pair[1].0)
        {
            return Err(bad());
        }
        Ok(final_manifest)
    })?;
    let [descriptor, resources @ ..] = companions.as_slice() else {
        return Err(bad());
    };
    let (descriptor_bytes, descriptor_hash) = read_member(
        &tree,
        &stage.directory,
        &[SHADOW, &format!("{}.json", descriptor.0)],
        MANIFEST_LIMIT,
        check,
    )?;
    let descriptor_value: Descriptor =
        serde_json::from_slice(&descriptor_bytes).map_err(|_| bad())?;
    if descriptor_hash != descriptor.0
        || descriptor_bytes.len() as u64 != descriptor.1
        || receipt.bytes > OUTPUT_LIMIT
        || descriptor_value.version != 1
        || descriptor_value.source != base.source
        || descriptor_value.inventory_sha256 != inventory_sha256
        || descriptor_value.projection_policy_sha256 != projection_policy_sha256
        || descriptor_value
            .projection_math
            .as_deref()
            .is_some_and(|math| math != "binary64-v1")
    {
        return Err(bad());
    }
    let allowed: BTreeMap<_, _> = resources
        .iter()
        .map(|(sha, size)| (sha.as_str(), *size))
        .collect();
    let mut used = BTreeSet::new();
    for (variant, expected) in descriptor_value
        .variants
        .iter()
        .zip([Quality::Compact, Quality::Detailed])
    {
        if variant.quality != expected || variant.projections.is_empty() {
            return Err(bad());
        }
        for projection in &variant.projections {
            let Resource { sha256, bytes } = &projection.resource;
            if allowed.get(sha256.as_str()) != Some(bytes) {
                return Err(bad());
            }
            used.insert(sha256.as_str());
        }
    }
    if used.len() != allowed.len() {
        return Err(bad());
    }
    tree.recheck(&stage.directory, check)?;
    base.check_stage(stage, journal)?;
    Ok((receipt, tree))
}
