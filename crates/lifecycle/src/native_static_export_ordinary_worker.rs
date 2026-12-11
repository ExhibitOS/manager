// SPDX-License-Identifier: Apache-2.0
//! Closed requests on the original owned Bake Worker stdin/stdout.
use super::{
    DetailJournal, DetailStage, DirectoryIdentity, Result, bad, detail_read, detail_stdout_end,
    detail_write, digest, hash_valid,
    ordinary_stage::{VerifiedBase, verify_base},
    ordinary_wire::{Settled, Source},
    uuid,
};
use serde::{Deserialize, Serialize};
use std::io::{Read, Write};
use std::process::ChildStdin;

const CONTROL: usize = 4096;
const STAGE: usize = 1024;
const PLAN: usize = 2 * 1024 * 1024;
const RASTER: usize = 25 * 1024 * 1024;

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub(super) struct Planner<'a> {
    pub(super) bytes: u64,
    pub(super) sha256: &'a str,
    pub(super) shared_stage_bytes: u64,
    pub(super) shared_stage_sha256: &'a str,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub(super) struct Start<'a> {
    pub(super) job_id: &'a str,
    pub(super) runtime_generation: &'a str,
    pub(super) workspace_id: &'a str,
    pub(super) tenant_id: &'a str,
    pub(super) principal_id: &'a str,
    pub(super) publication_id: &'a str,
    pub(super) revision_sha256: &'a str,
    pub(super) origin: &'a str,
    pub(super) runtime_manifest_sha256: &'a str,
    pub(super) renderer_sha256: &'a str,
    pub(super) planner: Planner<'a>,
    pub(super) reservation_id: &'a str,
}

fn origin_valid(origin: &str) -> bool {
    origin
        .strip_prefix("http://127.0.0.1:")
        .and_then(|port| port.parse::<u16>().ok().map(|n| (port, n)))
        .is_some_and(|(port, n)| n >= 1024 && n.to_string() == port)
}

fn exchange_valid(id: &str) -> bool {
    id.len() == 32
        && id
            .bytes()
            .all(|byte| byte.is_ascii_digit() || (b'a'..=b'f').contains(&byte))
}

fn read_bytes(
    input: &mut impl Read,
    limit: usize,
    check: &impl Fn() -> Result<()>,
) -> Result<Vec<u8>> {
    let mut prefix = [0; 4];
    detail_read(input, &mut prefix, check)?;
    let bytes = u32::from_be_bytes(prefix) as usize;
    if !(1..=limit).contains(&bytes) {
        return Err(bad());
    }
    let mut body = vec![0; bytes];
    detail_read(input, &mut body, check)?;
    Ok(body)
}

fn write_bytes(
    output: &mut impl Write,
    bytes: &[u8],
    limit: usize,
    check: &impl Fn() -> Result<()>,
) -> Result<()> {
    if !(1..=limit).contains(&bytes.len()) {
        return Err(bad());
    }
    detail_write(output, &(bytes.len() as u32).to_be_bytes(), check)?;
    detail_write(output, bytes, check)
}

fn send(
    output: &mut impl Write,
    value: &impl Serialize,
    limit: usize,
    check: &impl Fn() -> Result<()>,
) -> Result<()> {
    let body = serde_json::to_vec(value).map_err(|_| bad())?;
    write_bytes(output, &body, limit, check)
}

pub(super) fn write_start(
    output: &mut impl Write,
    start: &Start<'_>,
    root: DirectoryIdentity,
    check: &impl Fn() -> Result<()>,
) -> Result<()> {
    if ![
        start.job_id,
        start.runtime_generation,
        start.workspace_id,
        start.tenant_id,
        start.principal_id,
        start.publication_id,
        start.reservation_id,
    ]
    .into_iter()
    .all(uuid)
        || ![
            start.revision_sha256,
            start.runtime_manifest_sha256,
            start.renderer_sha256,
            start.planner.sha256,
            start.planner.shared_stage_sha256,
        ]
        .into_iter()
        .all(hash_valid)
        || !(1..=RASTER as u64).contains(&start.planner.bytes)
        || !(1..=PLAN as u64).contains(&start.planner.shared_stage_bytes)
        || !origin_valid(start.origin)
        || root.device == 0
        || root.inode == 0
    {
        return Err(bad());
    }
    #[derive(Serialize)]
    #[serde(rename_all = "camelCase")]
    struct Frame<'a> {
        version: u32,
        kind: &'static str,
        #[serde(flatten)]
        start: &'a Start<'a>,
        root_identity: Root,
    }
    #[derive(Serialize)]
    struct Root {
        device: String,
        inode: String,
    }
    send(
        output,
        &Frame {
            version: 1,
            kind: "start",
            start,
            root_identity: Root {
                device: root.device.to_string(),
                inode: root.inode.to_string(),
            },
        },
        CONTROL,
        check,
    )
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub(super) struct BaseReceipt {
    pub(super) publication_id: String,
    pub(super) revision_sha256: String,
    pub(super) index_sha256: String,
    pub(super) manifest_sha256: String,
    pub(super) files: u64,
    pub(super) bytes: u64,
    pub(super) output: String,
}

#[derive(Deserialize)]
#[serde(
    tag = "kind",
    rename_all = "kebab-case",
    rename_all_fields = "camelCase",
    deny_unknown_fields
)]
pub(super) enum Frame {
    Base {
        version: u32,
        job_id: String,
        runtime_generation: String,
        receipt: BaseReceipt,
        source: Source,
        exchange_id: String,
    },
    PregrantPlan {
        version: u32,
        job_id: String,
        runtime_generation: String,
        base_manifest_sha256: String,
        runtime_manifest_sha256: String,
        planner_sha256: String,
        source: Source,
        plan_bytes: usize,
        plan_sha256: String,
    },
    Observe {
        version: u32,
        job_id: String,
        runtime_generation: String,
        base_manifest_sha256: String,
        origin: String,
        cookie: String,
        exchange_id: String,
    },
    ObserverRetired {
        version: u32,
        job_id: String,
        runtime_generation: String,
        base_manifest_sha256: String,
        exchange_id: String,
    },
    SettledResources {
        version: u32,
        job_id: String,
        runtime_generation: String,
        base_manifest_sha256: String,
        exchange_id: String,
    },
    Staged {
        version: u32,
        job_id: String,
        manifest_sha256: String,
        exchange_id: String,
    },
    AwaitingAuthority {
        version: u32,
        job_id: String,
        manifest_sha256: String,
        exchange_id: String,
    },
    Ready {
        version: u32,
        job_id: String,
        manifest_sha256: String,
    },
}

impl Frame {
    pub(super) fn read(
        input: &mut impl Read,
        job: &str,
        generation: &str,
        check: &impl Fn() -> Result<()>,
    ) -> Result<Self> {
        let body = read_bytes(input, CONTROL, check)?;
        let frame = serde_json::from_slice::<Self>(&body).map_err(|_| bad())?;
        let owned =
            |version, id: &str, epoch: &str| version == 1 && id == job && epoch == generation;
        let good = match &frame {
            Self::Base {
                version,
                job_id,
                runtime_generation,
                receipt,
                source,
                exchange_id,
            } => {
                owned(*version, job_id, runtime_generation)
                    && exchange_valid(exchange_id)
                    && receipt.output == "."
                    && receipt.publication_id == source.publication_id
                    && receipt.revision_sha256 == source.revision_sha256
                    && receipt.index_sha256 == source.index_sha256
                    && hash_valid(&receipt.manifest_sha256)
            }
            Self::PregrantPlan {
                version,
                job_id,
                runtime_generation,
                base_manifest_sha256,
                runtime_manifest_sha256,
                planner_sha256,
                plan_bytes,
                plan_sha256,
                ..
            } => {
                owned(*version, job_id, runtime_generation)
                    && (1..=PLAN).contains(plan_bytes)
                    && [
                        base_manifest_sha256,
                        runtime_manifest_sha256,
                        planner_sha256,
                        plan_sha256,
                    ]
                    .into_iter()
                    .all(|sha| hash_valid(sha))
            }
            Self::Observe {
                version,
                job_id,
                runtime_generation,
                base_manifest_sha256,
                origin,
                cookie,
                exchange_id,
            } => {
                owned(*version, job_id, runtime_generation)
                    && hash_valid(base_manifest_sha256)
                    && exchange_valid(exchange_id)
                    && origin_valid(origin)
                    && cookie.len() == 43
                    && cookie
                        .bytes()
                        .all(|b| b.is_ascii_alphanumeric() || b"-_".contains(&b))
            }
            Self::ObserverRetired {
                version,
                job_id,
                runtime_generation,
                base_manifest_sha256,
                exchange_id,
            }
            | Self::SettledResources {
                version,
                job_id,
                runtime_generation,
                base_manifest_sha256,
                exchange_id,
            } => {
                owned(*version, job_id, runtime_generation)
                    && hash_valid(base_manifest_sha256)
                    && exchange_valid(exchange_id)
            }
            Self::Staged {
                version,
                job_id,
                manifest_sha256,
                exchange_id,
            }
            | Self::AwaitingAuthority {
                version,
                job_id,
                manifest_sha256,
                exchange_id,
            } => {
                *version == 1
                    && job_id == job
                    && hash_valid(manifest_sha256)
                    && exchange_valid(exchange_id)
                    && body.len() <= STAGE
            }
            Self::Ready {
                version,
                job_id,
                manifest_sha256,
            } => {
                *version == 1 && job_id == job && hash_valid(manifest_sha256) && body.len() <= STAGE
            }
        };
        if !good {
            return Err(bad());
        }
        Ok(frame)
    }

    pub(super) fn take_plan(
        &self,
        input: &mut impl Read,
        check: &impl Fn() -> Result<()>,
    ) -> Result<Vec<u8>> {
        let Self::PregrantPlan {
            plan_bytes,
            plan_sha256,
            ..
        } = self
        else {
            return Err(bad());
        };
        let bytes = read_bytes(input, PLAN, check)?;
        if bytes.len() != *plan_bytes
            || digest(&bytes) != *plan_sha256
            || std::str::from_utf8(&bytes).is_err()
        {
            return Err(bad());
        }
        Ok(bytes)
    }
}

pub(super) fn echo_base(
    output: &mut impl Write,
    kind: &'static str,
    job: &str,
    generation: &str,
    base: &str,
    exchange_id: &str,
    check: &impl Fn() -> Result<()>,
) -> Result<()> {
    if !matches!(
        kind,
        "verified-base" | "retire-observer" | "resource-credit-accepted"
    ) || !exchange_valid(exchange_id)
        || !uuid(job)
        || !uuid(generation)
        || !hash_valid(base)
    {
        return Err(bad());
    }
    send(
        output,
        &serde_json::json!({"version":1,"kind":kind,"jobId":job,"runtimeGeneration":generation,
        "baseManifestSha256":base,"exchangeId":exchange_id}),
        CONTROL,
        check,
    )
}

pub(super) fn write_settled(
    output: &mut impl Write,
    job: &str,
    generation: &str,
    exchange_id: &str,
    settled: &Settled,
    check: &impl Fn() -> Result<()>,
) -> Result<()> {
    #[derive(Serialize)]
    #[serde(rename_all = "camelCase")]
    struct Frame<'a> {
        version: u32,
        kind: &'static str,
        status: &'static str,
        settlement_version: u32,
        job_id: &'a str,
        runtime_generation: &'a str,
        exchange_id: &'a str,
        base_manifest_sha256: &'a str,
        source: &'a Source,
        plan: &'a serde_json::value::RawValue,
        captures: &'a [super::ordinary_wire::Raster],
    }
    if !exchange_valid(exchange_id) {
        return Err(bad());
    }
    send(
        output,
        &Frame {
            version: 1,
            kind: "settled",
            status: "complete",
            settlement_version: 1,
            job_id: job,
            runtime_generation: generation,
            exchange_id,
            base_manifest_sha256: &settled.base_manifest_sha256,
            source: &settled.source,
            plan: &settled.plan,
            captures: &settled.captures,
        },
        PLAN,
        check,
    )
}

pub(super) fn write_raster(
    output: &mut impl Write,
    pixels: &[u8],
    check: &impl Fn() -> Result<()>,
) -> Result<()> {
    write_bytes(output, pixels, RASTER, check)
}

pub(super) fn verify_staging(
    output: &mut impl Write,
    job: &str,
    manifest: &str,
    exchange_id: &str,
    check: &impl Fn() -> Result<()>,
) -> Result<()> {
    if !exchange_valid(exchange_id) || !hash_valid(manifest) {
        return Err(bad());
    }
    send(
        output,
        &serde_json::json!({"version":1,"kind":"verified-staging","jobId":job,
        "manifestSha256":manifest,"exchangeId":exchange_id}),
        STAGE,
        check,
    )
}

pub(super) fn settle_and_close(
    output: &mut Option<ChildStdin>,
    start: &Start<'_>,
    manifest: &str,
    source: &Source,
    exchange_id: &str,
    check: &impl Fn() -> Result<()>,
) -> Result<()> {
    if !exchange_valid(exchange_id) || !hash_valid(manifest) {
        return Err(bad());
    }
    let writer = output.as_mut().ok_or_else(bad)?;
    send(
        writer,
        &serde_json::json!({"version":1,"kind":"authority-settled","jobId":start.job_id,
        "runtimeGeneration":start.runtime_generation,"reservationId":start.reservation_id,"manifestSha256":manifest,
        "indexSha256":source.index_sha256,"bodySha256":source.body_sha256,"settlement":"complete","exchangeId":exchange_id}),
        STAGE,
        check,
    )?;
    drop(output.take());
    Ok(())
}

pub(super) fn verify_worker_base(
    input: &mut impl Read,
    output: &mut impl Write,
    start: &Start<'_>,
    stage: &DetailStage,
    journal: &DetailJournal,
    check: &impl Fn() -> Result<()>,
) -> Result<VerifiedBase> {
    let Frame::Base {
        receipt,
        source,
        exchange_id,
        ..
    } = Frame::read(input, start.job_id, start.runtime_generation, check)?
    else {
        return Err(bad());
    };
    if receipt.publication_id != start.publication_id
        || receipt.revision_sha256 != start.revision_sha256
    {
        return Err(bad());
    }
    let base = verify_base(stage, journal, &receipt.manifest_sha256, &source, check)?;
    if base.receipt.bytes != receipt.bytes || base.receipt.files != receipt.files {
        return Err(bad());
    }
    base.recheck(stage, journal, check)?;
    echo_base(
        output,
        "verified-base",
        start.job_id,
        start.runtime_generation,
        &receipt.manifest_sha256,
        &exchange_id,
        check,
    )?;
    Ok(base)
}

pub(super) fn verify_ready(
    input: &mut impl Read,
    job: &str,
    generation: &str,
    manifest: &str,
    check: &impl Fn() -> Result<()>,
) -> Result<()> {
    if !matches!(Frame::read(input, job, generation, check)?, Frame::Ready { manifest_sha256, .. } if manifest_sha256 == manifest)
    {
        return Err(bad());
    }
    detail_stdout_end(input, check)
}
