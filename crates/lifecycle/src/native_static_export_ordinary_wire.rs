// SPDX-License-Identifier: Apache-2.0
//! Closed correlation and bounded capture for the original Native owner pipe.
use super::{BTreeSet, Uuid, hash_valid};
use base64::{Engine as _, engine::general_purpose::STANDARD};
use serde::{Deserialize, Deserializer, Serialize, de::IgnoredAny};
use serde_json::value::RawValue;

const INVALID: &str = "NATIVE_PROTOCOL_INVALID";
const CHUNK_LIMIT: usize = 1024 * 1024;
const PLAN_LIMIT: usize = 2 * 1024 * 1024;
const RESOURCE_LIMIT: u64 = 25 * 1024 * 1024;
const ROSTER_LIMIT: u64 = 100 * 1024 * 1024;
const ROSTER_ENTRIES: usize = 64;

pub(crate) fn check_followup_fields(line: &[u8]) -> Result<(), serde_json::Error> {
    #[derive(Deserialize)]
    #[serde(deny_unknown_fields)]
    struct Fields {
        #[serde(rename = "version")]
        _version: IgnoredAny,
        #[serde(rename = "id")]
        _id: IgnoredAny,
        #[serde(rename = "command")]
        _command: IgnoredAny,
        #[serde(rename = "selection_token")]
        _selection_token: IgnoredAny,
        #[serde(rename = "ordinaryBake")]
        _ordinary_bake: IgnoredAny,
        #[serde(rename = "capture")]
        _capture: Option<IgnoredAny>,
    }
    serde_json::from_slice::<Fields>(line).map(|_| ())
}

pub(crate) fn check_start_fields(line: &[u8]) -> Result<(), serde_json::Error> {
    #[derive(Deserialize)]
    #[serde(deny_unknown_fields)]
    struct SavedHeadFields {
        #[serde(rename = "exhibitionId")]
        _exhibition_id: IgnoredAny,
        #[serde(rename = "etag")]
        _etag: IgnoredAny,
        #[serde(rename = "requestId")]
        _request_id: IgnoredAny,
        #[serde(rename = "revision")]
        _revision: IgnoredAny,
        #[serde(rename = "editVersion")]
        _edit_version: IgnoredAny,
        #[serde(rename = "revisionSha256")]
        _revision_sha256: IgnoredAny,
    }
    #[derive(Deserialize)]
    #[serde(deny_unknown_fields)]
    struct ExportFields {
        #[serde(rename = "publicationId")]
        _publication_id: IgnoredAny,
        #[serde(rename = "output")]
        _output: IgnoredAny,
        #[serde(rename = "privateEditor")]
        _private_editor: IgnoredAny,
        #[serde(rename = "outputParentIdentity")]
        _output_parent_identity: IgnoredAny,
        #[serde(rename = "savedHead")]
        _saved_head: SavedHeadFields,
        #[serde(rename = "ordinaryBake")]
        _ordinary_bake: IgnoredAny,
    }
    #[derive(Deserialize)]
    #[serde(deny_unknown_fields)]
    struct Fields {
        #[serde(rename = "version")]
        _version: IgnoredAny,
        #[serde(rename = "id")]
        _id: IgnoredAny,
        #[serde(rename = "command")]
        _command: IgnoredAny,
        #[serde(rename = "selection_token")]
        _selection_token: IgnoredAny,
        #[serde(rename = "export")]
        _export: ExportFields,
    }
    serde_json::from_slice::<Fields>(line).map(|_| ())
}

pub(crate) fn present<'de, D, T>(deserializer: D) -> Result<Option<T>, D::Error>
where
    D: Deserializer<'de>,
    T: Deserialize<'de>,
{
    T::deserialize(deserializer).map(Some)
}

pub(crate) fn canonical_id(id: &str) -> bool {
    Uuid::parse_str(id).is_ok_and(|value| !value.is_nil() && value.to_string() == id)
}

#[derive(Clone, Copy, Deserialize, Eq, PartialEq, Serialize)]
pub enum Kind {
    #[serde(rename = "ordinary-static-shadow-v1")]
    OrdinaryStaticShadowV1,
}

#[derive(Clone, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct Start {
    pub kind: Kind,
    pub attempt_id: String,
    pub runtime_generation: String,
}

impl Start {
    pub(super) fn valid(&self) -> bool {
        canonical_id(&self.attempt_id) && canonical_id(&self.runtime_generation)
    }
}

#[derive(Clone, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct Selector {
    pub kind: Kind,
    pub attempt_id: String,
    pub runtime_generation: String,
    #[serde(
        default,
        deserialize_with = "present",
        skip_serializing_if = "Option::is_none"
    )]
    pub job_id: Option<String>,
}

impl Selector {
    pub(crate) fn valid(&self, allocated: bool) -> bool {
        canonical_id(&self.attempt_id)
            && canonical_id(&self.runtime_generation)
            && self.job_id.as_deref().map_or(!allocated, canonical_id)
    }
}

pub enum Followup {
    Status(Selector),
    Cancel(Selector),
    Capture(Selector, Capture),
}

pub enum Capture {
    Offer,
    RetireObserver {
        base_manifest_sha256: String,
    },
    Settled(Settled),
    RasterChunk {
        base_manifest_sha256: String,
        index: u32,
        offset: u64,
        data: Vec<u8>,
    },
}

#[derive(Deserialize)]
#[serde(rename_all = "kebab-case")]
enum CaptureKind {
    Offer,
    RetireObserver,
    Settled,
    RasterChunk,
}

#[derive(Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct Source {
    pub publication_id: String,
    pub revision_sha256: String,
    pub index_sha256: String,
    pub body_sha256: String,
}

#[derive(Clone, Copy, Deserialize, Eq, Ord, PartialEq, PartialOrd, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum Quality {
    Compact,
    Detailed,
}

#[derive(Clone, Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
pub struct Raster {
    pub quality: Quality,
    pub light: String,
    pub width: u32,
    pub height: u32,
    pub sha256: String,
    pub bytes: u64,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct Settled {
    #[serde(rename = "kind")]
    _kind: CaptureKind,
    pub base_manifest_sha256: String,
    pub source: Source,
    pub settlement_version: u32,
    // Keep nested JSON bytes intact. The Worker validates its planner schema
    // and rejects duplicate keys before it compares the independently held plan.
    pub plan: Box<RawValue>,
    pub captures: Vec<Raster>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Plan<'a> {
    base_manifest_sha256: &'a str,
    inventory_sha256: &'a str,
    projection_policy_sha256: &'a str,
    #[serde(rename = "inventory", borrow)]
    _inventory: &'a RawValue,
    #[serde(borrow)]
    sampling: Vec<&'a RawValue>,
}

impl Capture {
    pub(crate) fn parse(raw: &RawValue) -> Result<Self, &'static str> {
        #[derive(Deserialize)]
        struct Tagged {
            kind: CaptureKind,
        }
        #[derive(Deserialize)]
        #[serde(deny_unknown_fields)]
        struct Offer {
            #[serde(rename = "kind")]
            _kind: CaptureKind,
        }
        #[derive(Deserialize)]
        #[serde(rename_all = "camelCase", deny_unknown_fields)]
        struct Retire {
            #[serde(rename = "kind")]
            _kind: CaptureKind,
            base_manifest_sha256: String,
        }
        #[derive(Deserialize)]
        #[serde(rename_all = "camelCase", deny_unknown_fields)]
        struct RasterChunk {
            #[serde(rename = "kind")]
            _kind: CaptureKind,
            base_manifest_sha256: String,
            index: u32,
            offset: u64,
            data: String,
        }

        let tag: Tagged = serde_json::from_str(raw.get()).map_err(|_| INVALID)?;
        match tag.kind {
            CaptureKind::Offer => {
                serde_json::from_str::<Offer>(raw.get()).map_err(|_| INVALID)?;
                Ok(Self::Offer)
            }
            CaptureKind::RetireObserver => {
                let frame: Retire = serde_json::from_str(raw.get()).map_err(|_| INVALID)?;
                if !hash_valid(&frame.base_manifest_sha256) {
                    return Err(INVALID);
                }
                Ok(Self::RetireObserver {
                    base_manifest_sha256: frame.base_manifest_sha256,
                })
            }
            CaptureKind::Settled => {
                if raw.get().len() > PLAN_LIMIT {
                    return Err(INVALID);
                }
                let frame: Settled = serde_json::from_str(raw.get()).map_err(|_| INVALID)?;
                let source = &frame.source;
                let plan: Plan<'_> = serde_json::from_str(frame.plan.get()).map_err(|_| INVALID)?;
                let mut seen = BTreeSet::new();
                let total = frame.captures.iter().try_fold(0u64, |total, raster| {
                    let pixels =
                        (u64::from(raster.width) * u64::from(raster.height)).checked_mul(4);
                    if !(1..=RESOURCE_LIMIT).contains(&raster.bytes)
                        || !hash_valid(&raster.sha256)
                        || pixels != Some(raster.bytes)
                        || raster.light.is_empty()
                        || raster.light.encode_utf16().count() > 200
                        || !seen.insert((raster.quality, raster.light.as_str()))
                    {
                        return None;
                    }
                    total.checked_add(raster.bytes)
                });
                if frame.settlement_version != 1
                    || !canonical_id(&source.publication_id)
                    || frame.captures.len() > ROSTER_ENTRIES
                    || frame.captures.len() != plan.sampling.len()
                    || plan.base_manifest_sha256 != frame.base_manifest_sha256
                    || !hash_valid(plan.inventory_sha256)
                    || !hash_valid(plan.projection_policy_sha256)
                    || ![
                        &frame.base_manifest_sha256,
                        &source.revision_sha256,
                        &source.index_sha256,
                        &source.body_sha256,
                    ]
                    .into_iter()
                    .all(|sha| hash_valid(sha))
                    || !total.is_some_and(|total| (1..=ROSTER_LIMIT).contains(&total))
                {
                    return Err(INVALID);
                }
                Ok(Self::Settled(frame))
            }
            CaptureKind::RasterChunk => {
                let frame: RasterChunk = serde_json::from_str(raw.get()).map_err(|_| INVALID)?;
                if frame.data.is_empty()
                    || frame.data.len() > CHUNK_LIMIT.div_ceil(3) * 4
                    || !hash_valid(&frame.base_manifest_sha256)
                    || frame.index as usize >= ROSTER_ENTRIES
                    || frame.offset >= RESOURCE_LIMIT
                {
                    return Err(INVALID);
                }
                let data = STANDARD.decode(&frame.data).map_err(|_| INVALID)?;
                if data.len() > CHUNK_LIMIT
                    || frame.offset + data.len() as u64 > RESOURCE_LIMIT
                    || STANDARD.encode(&data) != frame.data
                {
                    return Err(INVALID);
                }
                Ok(Self::RasterChunk {
                    base_manifest_sha256: frame.base_manifest_sha256,
                    index: frame.index,
                    offset: frame.offset,
                    data,
                })
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::installations::native_ui::{Command, Request};
    use serde_json::json;

    #[test]
    fn ordinary_capture_accepts_the_exact_swift_wire_vector() {
        let line = concat!(
            r#"{"capture":{"baseManifestSha256":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","data":"////","index":2,"kind":"raster-chunk","offset":1048576},"command":"static_export_bake_capture","id":7,"ordinaryBake":{"attemptId":"11111111-1111-4111-8111-111111111111","jobId":"33333333-3333-4333-8333-333333333333","kind":"ordinary-static-shadow-v1","runtimeGeneration":"22222222-2222-4222-8222-222222222222"},"selection_token":"fixture","version":1}"#,
            "\n"
        );
        assert_eq!(line.len(), 460);
        assert_eq!(
            super::super::digest(line.as_bytes()),
            "88c3efd6d285afd8dbcbbd9768a6a540f3164a91982280f62b9e625c9943e2a4"
        );
        let request = Request::from_json_line(line.as_bytes()).unwrap();
        assert_eq!(request.id, 7);
        assert!(
            matches!(request.command, Command::OrdinaryBakeFollowup { followup:
            Followup::Capture(_, Capture::RasterChunk { index: 2, offset: 1_048_576, data, .. }), .. }
            if data == [0xff; 3])
        );
    }

    #[test]
    fn ordinary_capture_requires_exact_wire_fields_and_canonical_chunk() {
        let admitted = json!({
            "version":1,"id":1,"command":"static_export_bake_capture","selection_token":"selected",
            "ordinaryBake":{"kind":"ordinary-static-shadow-v1","attemptId":"00000000-0000-4000-8000-000000000001",
                "runtimeGeneration":"00000000-0000-4000-8000-000000000002","jobId":"00000000-0000-4000-8000-000000000003"},
            "capture":{"kind":"raster-chunk","baseManifestSha256":"a".repeat(64),"index":0,"offset":0,"data":"AAECAw=="},
        });
        let read = |value| Request::from_json_line(&serde_json::to_vec(&value).unwrap());
        let request = read(admitted.clone()).unwrap();
        assert!(
            matches!(request.command, Command::OrdinaryBakeFollowup { followup:
            Followup::Capture(_, Capture::RasterChunk { index: 0, offset: 0, data, .. }), .. }
            if data == [0, 1, 2, 3])
        );
        let mut bad = admitted.clone();
        bad["capture"]["data"] = json!("AAECAw");
        assert!(read(bad).is_err());
        bad = admitted.clone();
        bad["capture"]["bytesBase64"] = json!("AAECAw==");
        assert!(read(bad).is_err());
        bad = admitted.clone();
        bad["document"] = serde_json::Value::Null;
        assert!(read(bad).is_err());
        bad = admitted.clone();
        bad["capture"]["index"] = json!(64);
        assert!(read(bad).is_err());
        bad = admitted.clone();
        bad["capture"]["offset"] = json!(RESOURCE_LIMIT - 1);
        assert!(read(bad).is_err());
        bad = admitted;
        bad["ordinaryBake"].as_object_mut().unwrap().remove("jobId");
        assert!(read(bad.clone()).is_err());
        bad["command"] = json!("static_export_cancel");
        bad.as_object_mut().unwrap().remove("capture");
        assert!(read(bad.clone()).is_err());
        bad["command"] = json!("static_export_status");
        assert!(matches!(
            read(bad).unwrap().command,
            Command::OrdinaryBakeFollowup {
                followup: Followup::Status(_),
                ..
            }
        ));
    }
}
