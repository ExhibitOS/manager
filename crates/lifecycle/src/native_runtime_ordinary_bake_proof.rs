// SPDX-License-Identifier: Apache-2.0
//! Cross-language request proof using the original owner connection's key.
use super::{Result, Uuid, err, hash_valid, owner_binding_encoding::hmac_sha256};
use serde_json::Value;

const DOMAIN: &[u8] = b"ExhibitOS/native-ordinary-bake/request/v1\0";
const MAX_SAFE_INTEGER: u64 = (1 << 53) - 1;

pub(super) struct Scope<'a> {
    pub(super) workspace: &'a str,
    pub(super) tenant: &'a str,
    pub(super) principal: &'a str,
    pub(super) generation: &'a str,
    pub(super) runtime_manifest: &'a str,
}

#[derive(Clone, Copy)]
pub(crate) struct Job<'a> {
    pub(crate) exhibition: &'a str,
    pub(crate) job: &'a str,
    pub(crate) request: &'a str,
    pub(crate) publication: &'a str,
    pub(crate) revision: &'a str,
    pub(crate) if_match: &'a str,
    pub(crate) saved_draft: &'a str,
    pub(crate) saved_revision: u64,
    pub(crate) saved_edit_version: u64,
    pub(crate) expires_at_ms: u64,
}

#[derive(Clone, Copy)]
pub(crate) struct Settlement<'a> {
    pub(crate) reservation: &'a str,
    pub(crate) index: &'a str,
    pub(crate) body: &'a str,
    pub(crate) manifest: &'a str,
    outcome: Outcome,
}

#[derive(Clone, Copy)]
enum Outcome {
    Complete,
    #[cfg(test)]
    Absent,
}

impl<'a> Settlement<'a> {
    pub(crate) fn complete(
        reservation: &'a str,
        index: &'a str,
        body: &'a str,
        manifest: &'a str,
    ) -> Self {
        Self {
            reservation,
            index,
            body,
            manifest,
            outcome: Outcome::Complete,
        }
    }
}

fn is_id(value: &str) -> bool {
    Uuid::parse_str(value).is_ok_and(|id| id.to_string() == value)
}

pub(super) fn proof(
    key: &[u8; 32],
    scope: &Scope<'_>,
    job: &Job<'_>,
    final_stage: Option<Settlement<'_>>,
) -> Result<String> {
    let invalid = || err("NATIVE_ORDINARY_BAKE_UNAVAILABLE");
    let canonical_etag = job
        .if_match
        .strip_prefix("\"studio-r")
        .and_then(|etag| etag.strip_suffix('"'))
        .and_then(|etag| etag.split_once('-'))
        .is_some_and(|(revision, digest)| {
            revision == job.saved_revision.to_string() && hash_valid(digest)
        });
    if ![
        scope.workspace,
        scope.tenant,
        scope.principal,
        scope.generation,
        job.exhibition,
        job.job,
        job.request,
        job.publication,
        job.saved_draft,
    ]
    .into_iter()
    .all(is_id)
        || ![scope.runtime_manifest, job.revision]
            .into_iter()
            .all(hash_valid)
        || !canonical_etag
        || !(1..=MAX_SAFE_INTEGER).contains(&job.saved_revision)
        || job.saved_edit_version > MAX_SAFE_INTEGER
        || !(1..=MAX_SAFE_INTEGER).contains(&job.expires_at_ms)
    {
        return Err(invalid());
    }
    let phase = if final_stage.is_some() {
        "settle"
    } else {
        "prepare"
    };
    let mut fields: Vec<Value> = [
        phase,
        scope.workspace,
        scope.tenant,
        scope.principal,
        scope.generation,
        scope.runtime_manifest,
        job.exhibition,
        job.job,
        job.request,
        job.publication,
        job.revision,
        job.if_match,
        job.saved_draft,
    ]
    .into_iter()
    .map(Value::from)
    .collect();
    fields.extend(
        [
            job.saved_revision,
            job.saved_edit_version,
            job.expires_at_ms,
        ]
        .map(Value::from),
    );
    if let Some(final_stage) = final_stage {
        if !is_id(final_stage.reservation)
            || ![final_stage.index, final_stage.body, final_stage.manifest]
                .into_iter()
                .all(hash_valid)
        {
            return Err(invalid());
        }
        fields.extend(
            [
                final_stage.reservation,
                final_stage.index,
                final_stage.body,
                final_stage.manifest,
                match final_stage.outcome {
                    Outcome::Complete => "complete",
                    #[cfg(test)]
                    Outcome::Absent => "absent",
                },
            ]
            .map(Value::from),
        );
    }
    let mut message = DOMAIN.to_vec();
    serde_json::to_writer(&mut message, &fields).map_err(|_| invalid())?;
    Ok(hmac_sha256(key, &message)
        .iter()
        .map(|byte| format!("{byte:02x}"))
        .collect())
}

#[test]
fn ordinary_bake_owner_proof_matches_platform_prepare_and_absent_settle_vectors() {
    let key = std::array::from_fn(|i| i as u8);
    let ids: Vec<_> = (1..=10)
        .map(|i| format!("00000000-0000-4000-8000-{i:012}"))
        .collect();
    let scope = Scope {
        workspace: &ids[0],
        tenant: &ids[1],
        principal: &ids[2],
        generation: &ids[3],
        runtime_manifest: &"a".repeat(64),
    };
    let job = Job {
        exhibition: &ids[4],
        job: &ids[5],
        request: &ids[6],
        publication: &ids[7],
        revision: &"b".repeat(64),
        if_match: &format!("\"studio-r9-{}\"", "c".repeat(64)),
        saved_draft: &ids[8],
        saved_revision: 9,
        saved_edit_version: 13,
        expires_at_ms: 1_800_000_000_000,
    };
    let final_stage = Settlement {
        reservation: &ids[9],
        index: &"d".repeat(64),
        body: &"e".repeat(64),
        manifest: &"1".repeat(64),
        outcome: Outcome::Absent,
    };
    assert_eq!(
        proof(&key, &scope, &job, None).unwrap(),
        "27be1321851581be5357cbf0675e697db2ea6cf358c659fa33701b4a8d1e7e80"
    );
    let absent = proof(&key, &scope, &job, Some(final_stage)).unwrap();
    assert_eq!(
        absent,
        "d0c4cea38c8a0c0dc3772739554078b11e6ab271079de427d59dc37e0abff855"
    );
    assert_ne!(
        absent,
        proof(
            &key,
            &scope,
            &job,
            Some(Settlement {
                outcome: Outcome::Complete,
                ..final_stage
            })
        )
        .unwrap()
    );
    assert!(
        proof(
            &key,
            &scope,
            &Job {
                saved_revision: 10,
                ..job
            },
            None
        )
        .is_err()
    );
    assert!(
        proof(
            &key,
            &scope,
            &Job {
                expires_at_ms: MAX_SAFE_INTEGER + 1,
                ..job
            },
            None
        )
        .is_err()
    );
    assert!(
        proof(
            &key,
            &scope,
            &job,
            Some(Settlement {
                manifest: &"A".repeat(64),
                ..final_stage
            })
        )
        .is_err()
    );
}
