// SPDX-License-Identifier: Apache-2.0
//! Compare the returned Descriptor to the independent plan and accepted rasters.
use super::{
    BTreeMap, Result, bad, hash_valid,
    ordinary_wire::{Quality, Settled, Source},
};
use serde::{
    Deserialize, Deserializer,
    de::{self, MapAccess, SeqAccess, Visitor},
};
use serde_json::{Map, Value, json};

pub(super) struct Binding {
    descriptor: Value,
    pub(super) resources: BTreeMap<String, u64>,
}

impl Binding {
    pub(super) fn from_plan(
        independent: &[u8],
        settled: &Settled,
        source: &Source,
    ) -> Result<Self> {
        let expected = parse_unique(independent)?;
        let returned = parse_unique(settled.plan.get().as_bytes())?;
        let fields = expected.as_object().ok_or_else(bad)?;
        let returned = returned.as_object().ok_or_else(bad)?;
        let names = [
            "baseManifestSha256",
            "inventory",
            "inventorySha256",
            "projectionPolicySha256",
            "sampling",
        ];
        if returned.len() != names.len()
            || names
                .iter()
                .any(|name| fields.get(*name).is_none() || fields.get(*name) != returned.get(*name))
            || expected["baseManifestSha256"].as_str()
                != Some(settled.base_manifest_sha256.as_str())
            || expected["inventory"]["source"] != serde_json::to_value(source).map_err(|_| bad())?
        {
            return Err(bad());
        }
        let inventory_sha256 = expected["inventorySha256"]
            .as_str()
            .filter(|sha| hash_valid(sha))
            .ok_or_else(bad)?;
        let projection_policy_sha256 = expected["projectionPolicySha256"]
            .as_str()
            .filter(|sha| hash_valid(sha))
            .ok_or_else(bad)?;
        let sampling = expected["sampling"]
            .as_array()
            .filter(|rows| !rows.is_empty())
            .ok_or_else(bad)?;
        let projection_math = sampling[0]["geometry"].get("projectionMath");
        if projection_math.is_some_and(|math| math.as_str() != Some("binary64-v1")) {
            return Err(bad());
        }
        let mut planned = BTreeMap::new();
        for row in sampling {
            if !row["geometry"].is_object()
                || row["geometry"].get("projectionMath") != projection_math
            {
                return Err(bad());
            }
            let quality = row["quality"].as_str().ok_or_else(bad)?;
            let light = row["light"].as_str().ok_or_else(bad)?;
            let projection = row["projection"].as_str().ok_or_else(bad)?;
            let width = row["width"].as_u64().ok_or_else(bad)?;
            let height = row["height"].as_u64().ok_or_else(bad)?;
            if planned
                .insert((quality, light), (projection, width, height))
                .is_some()
            {
                return Err(bad());
            }
        }
        let mut captures = BTreeMap::new();
        let mut resources = BTreeMap::new();
        for row in &settled.captures {
            let quality = match row.quality {
                Quality::Compact => "compact",
                Quality::Detailed => "detailed",
            };
            let slot = (quality, row.light.as_str());
            let (projection, width, height) = planned.remove(&slot).ok_or_else(bad)?;
            if width != u64::from(row.width)
                || height != u64::from(row.height)
                || !hash_valid(&row.sha256)
                || width
                    .checked_mul(height)
                    .and_then(|pixels| pixels.checked_mul(4))
                    != Some(row.bytes)
                || captures
                    .insert(slot, (projection, &row.sha256, row.bytes))
                    .is_some()
                || resources
                    .insert(row.sha256.clone(), row.bytes)
                    .is_some_and(|length| length != row.bytes)
            {
                return Err(bad());
            }
        }
        if !planned.is_empty() || captures.is_empty() {
            return Err(bad());
        }

        let variants = expected["inventory"]["variants"]
            .as_array()
            .filter(|rows| rows.len() == 2)
            .ok_or_else(bad)?;
        let mut descriptor_variants = Vec::new();
        for (variant, expected_quality) in variants.iter().zip(["compact", "detailed"]) {
            if variant["quality"].as_str() != Some(expected_quality) {
                return Err(bad());
            }
            let mut projections = Vec::new();
            for value in variant["projections"].as_array().ok_or_else(bad)? {
                let mut projection = value.as_object().ok_or_else(bad)?.clone();
                let light = projection
                    .get("light")
                    .and_then(Value::as_str)
                    .ok_or_else(bad)?;
                let (key, sha, bytes) = captures
                    .remove(&(expected_quality, light))
                    .ok_or_else(bad)?;
                if projection.get("key").and_then(Value::as_str) != Some(key)
                    || projection
                        .insert("resource".into(), json!({"sha256":sha,"bytes":bytes}))
                        .is_some()
                {
                    return Err(bad());
                }
                projections.push(projection);
            }
            let mut coverage = Vec::new();
            for edge in variant["coverage"].as_array().ok_or_else(bad)? {
                if edge["status"].as_str().ok_or_else(bad)? != "covered" {
                    continue;
                }
                let mut covered = Map::new();
                for name in ["light", "receiver", "proofSha256", "projections"] {
                    covered.insert(name.into(), edge.get(name).ok_or_else(bad)?.clone());
                }
                coverage.push(covered);
            }
            if projections.is_empty() {
                return Err(bad());
            }
            descriptor_variants.push(
                json!({"quality":expected_quality,"projections":projections,"coverage":coverage}),
            );
        }
        if !captures.is_empty() {
            return Err(bad());
        }
        let mut descriptor = json!({"version":1,"source":source,"inventorySha256":inventory_sha256,
            "projectionPolicySha256":projection_policy_sha256,"variants":descriptor_variants});
        if let Some(math) = projection_math {
            descriptor["projectionMath"] = math.clone();
        }
        Ok(Self {
            descriptor,
            resources,
        })
    }

    pub(super) fn verify_descriptor(&self, bytes: &[u8]) -> Result<()> {
        if parse_unique(bytes)? != self.descriptor {
            return Err(bad());
        }
        Ok(())
    }
}

fn parse_unique(bytes: &[u8]) -> Result<Value> {
    serde_json::from_slice::<UniqueValue>(bytes)
        .map(|value| value.0)
        .map_err(|_| bad())
}

// Duplicate nested properties must refuse before Value normalizes the keys.
struct UniqueValue(Value);
impl<'de> Deserialize<'de> for UniqueValue {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> std::result::Result<Self, D::Error> {
        struct Unique;
        impl<'de> Visitor<'de> for Unique {
            type Value = UniqueValue;
            fn expecting(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
                f.write_str("a JSON value with unique object keys")
            }
            fn visit_bool<E: de::Error>(self, value: bool) -> std::result::Result<Self::Value, E> {
                Ok(UniqueValue(value.into()))
            }
            fn visit_i64<E: de::Error>(self, value: i64) -> std::result::Result<Self::Value, E> {
                Ok(UniqueValue(value.into()))
            }
            fn visit_u64<E: de::Error>(self, value: u64) -> std::result::Result<Self::Value, E> {
                Ok(UniqueValue(value.into()))
            }
            fn visit_f64<E: de::Error>(self, value: f64) -> std::result::Result<Self::Value, E> {
                Ok(UniqueValue(value.into()))
            }
            fn visit_str<E: de::Error>(self, value: &str) -> std::result::Result<Self::Value, E> {
                Ok(UniqueValue(value.into()))
            }
            fn visit_unit<E: de::Error>(self) -> std::result::Result<Self::Value, E> {
                Ok(UniqueValue(Value::Null))
            }
            fn visit_seq<A: SeqAccess<'de>>(
                self,
                mut values: A,
            ) -> std::result::Result<Self::Value, A::Error> {
                let mut output = Vec::new();
                while let Some(UniqueValue(value)) = values.next_element()? {
                    output.push(value);
                }
                Ok(UniqueValue(Value::Array(output)))
            }
            fn visit_map<A: MapAccess<'de>>(
                self,
                mut values: A,
            ) -> std::result::Result<Self::Value, A::Error> {
                let mut output = Map::new();
                while let Some((key, UniqueValue(value))) =
                    values.next_entry::<String, UniqueValue>()?
                {
                    if output.insert(key, value).is_some() {
                        return Err(de::Error::custom("duplicate bake property"));
                    }
                }
                Ok(UniqueValue(Value::Object(output)))
            }
        }
        deserializer.deserialize_any(Unique)
    }
}

#[cfg(test)]
mod tests {
    use super::super::ordinary_wire::Capture;
    use super::*;

    #[test]
    fn final_descriptor_refuses_swapped_accepted_rasters_and_changed_coverage() {
        let source = Source {
            publication_id: "11111111-1111-4111-8111-111111111111".into(),
            revision_sha256: "1".repeat(64),
            index_sha256: "2".repeat(64),
            body_sha256: "3".repeat(64),
        };
        let base = "4".repeat(64);
        let compact = "5".repeat(64);
        let detailed = "6".repeat(64);
        let inventory_sha = "7".repeat(64);
        let policy_sha = "8".repeat(64);
        let coverage =
            json!({"light":"sun","receiver":"wall","proofSha256":"proof","projections":["clip"]});
        let mut covered = coverage.clone();
        covered["status"] = json!("covered");
        let projection =
            json!({"light":"sun","key":"clip","kind":"perspective","parameters":[1.25]});
        let inventory = json!({"source":source,"variants":[
            {"quality":"compact","projections":[projection],"coverage":[covered]},
            {"quality":"detailed","projections":[projection],"coverage":[covered]},
        ]});
        let plan = json!({"baseManifestSha256":base,"inventory":inventory,"inventorySha256":inventory_sha,
        "projectionPolicySha256":policy_sha,"sampling":[
            {"quality":"compact","light":"sun","projection":"clip","width":1,"height":1,"geometry":{"projectionMath":"binary64-v1"}},
            {"quality":"detailed","light":"sun","projection":"clip","width":1,"height":1,"geometry":{"projectionMath":"binary64-v1"}},
        ]});
        let raw: Box<serde_json::value::RawValue> = serde_json::value::to_raw_value(&json!({"kind":"settled","baseManifestSha256":base,
            "source":source,"settlementVersion":1,"plan":plan,"captures":[
                {"quality":"compact","light":"sun","width":1,"height":1,"bytes":4,"sha256":compact},
                {"quality":"detailed","light":"sun","width":1,"height":1,"bytes":4,"sha256":detailed},
            ]})).unwrap();
        let Capture::Settled(accepted) = Capture::parse(&raw).unwrap() else {
            panic!("settled fixture");
        };
        let binding =
            Binding::from_plan(&serde_json::to_vec(&plan).unwrap(), &accepted, &source).unwrap();
        let mut first = projection.clone();
        first["resource"] = json!({"sha256":compact,"bytes":4});
        let mut second = projection;
        second["resource"] = json!({"sha256":detailed,"bytes":4});
        let exact = json!({"version":1,"source":source,"inventorySha256":inventory_sha,"projectionPolicySha256":policy_sha,
        "projectionMath":"binary64-v1","variants":[
            {"quality":"compact","projections":[first],"coverage":[coverage]},
            {"quality":"detailed","projections":[second],"coverage":[coverage]},
        ]});
        assert!(
            binding
                .verify_descriptor(&serde_json::to_vec(&exact).unwrap())
                .is_ok()
        );
        let mut swapped = exact.clone();
        swapped["variants"][0]["projections"][0]["resource"]["sha256"] = json!(detailed);
        swapped["variants"][1]["projections"][0]["resource"]["sha256"] = json!(compact);
        assert!(
            binding
                .verify_descriptor(&serde_json::to_vec(&swapped).unwrap())
                .is_err()
        );
        let mut changed = exact;
        changed["variants"][0]["coverage"][0]["receiver"] = json!("different-wall");
        assert!(
            binding
                .verify_descriptor(&serde_json::to_vec(&changed).unwrap())
                .is_err()
        );
        assert!(parse_unique(br#"{"outer":{"x":1,"\u0078":1}}"#).is_err());
    }
}
