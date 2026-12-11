// SPDX-License-Identifier: Apache-2.0
//! The original Native Session is the only sender of this private request.
use super::ordinary_bake_proof::{Job, Scope, Settlement};
use super::{AtomicBool, Duration, Instant, LocalAuthority, Ordering, Result, Uuid, err};
use serde::Deserialize;
use serde_json::json;
use std::{
    io::{ErrorKind, Read, Write},
    net::{Ipv4Addr, SocketAddr, TcpStream},
    time::{SystemTime, UNIX_EPOCH},
};

const MAX_HEADER: usize = 8 * 1024;
const MAX_BODY: usize = 4096;
const PHASE_LIMIT: Duration = Duration::from_secs(10);
const POLL_LIMIT: Duration = Duration::from_millis(100);

pub(crate) enum AuthorityReply {
    Prepared { reservation: String },
    Settled,
}

fn unavailable() -> crate::LifecycleError {
    err("NATIVE_ORDINARY_BAKE_UNAVAILABLE")
}

#[derive(Deserialize)]
#[serde(
    tag = "state",
    rename_all = "lowercase",
    rename_all_fields = "camelCase",
    deny_unknown_fields
)]
enum Reply {
    Prepared {
        version: u32,
        job_id: String,
        runtime_generation: String,
        publication_id: String,
        revision_sha256: String,
        reservation_id: String,
        expires_at_ms: u64,
    },
    Settled {
        version: u32,
        job_id: String,
        runtime_generation: String,
        publication_id: String,
        revision_sha256: String,
        reservation_id: String,
        index_sha256: String,
        body_sha256: String,
        manifest_sha256: String,
        settlement: String,
    },
}

fn parse_reply(
    bytes: &[u8],
    scope: &Scope<'_>,
    job: &Job<'_>,
    settled: Option<Settlement<'_>>,
) -> Result<AuthorityReply> {
    let reply: Reply = serde_json::from_slice(bytes).map_err(|_| unavailable())?;
    let matches = |version, id: &str, generation: &str, publication: &str, revision: &str| {
        version == 1
            && id == job.job
            && generation == scope.generation
            && publication == job.publication
            && revision == job.revision
    };
    match (reply, settled) {
        (
            Reply::Prepared {
                version,
                job_id,
                runtime_generation,
                publication_id,
                revision_sha256,
                reservation_id,
                expires_at_ms,
            },
            None,
        ) if matches(
            version,
            &job_id,
            &runtime_generation,
            &publication_id,
            &revision_sha256,
        ) && expires_at_ms == job.expires_at_ms
            && Uuid::parse_str(&reservation_id)
                .is_ok_and(|id| !id.is_nil() && id.to_string() == reservation_id) =>
        {
            Ok(AuthorityReply::Prepared {
                reservation: reservation_id,
            })
        }
        (
            Reply::Settled {
                version,
                job_id,
                runtime_generation,
                publication_id,
                revision_sha256,
                reservation_id,
                index_sha256,
                body_sha256,
                manifest_sha256,
                settlement,
            },
            Some(expected),
        ) if matches(
            version,
            &job_id,
            &runtime_generation,
            &publication_id,
            &revision_sha256,
        ) && reservation_id == expected.reservation
            && index_sha256 == expected.index
            && body_sha256 == expected.body
            && manifest_sha256 == expected.manifest
            && settlement == "complete" =>
        {
            Ok(AuthorityReply::Settled)
        }
        _ => Err(unavailable()),
    }
}

fn body_length(header: &[u8]) -> Result<usize> {
    let mut lines = std::str::from_utf8(header)
        .map_err(|_| unavailable())?
        .split("\r\n");
    let mut status = lines.next().ok_or_else(unavailable)?.split(' ');
    if status.next() != Some("HTTP/1.1") || status.next() != Some("200") {
        return Err(unavailable());
    }
    let mut length = None;
    let mut json = false;
    let mut no_store = false;
    for line in lines {
        let (name, value) = line.split_once(':').ok_or_else(unavailable)?;
        let value = value.trim_matches([' ', '\t']);
        if name.is_empty()
            || !name
                .bytes()
                .all(|byte| byte.is_ascii_alphanumeric() || byte == b'-')
            || !value
                .bytes()
                .all(|byte| byte.is_ascii_graphic() || matches!(byte, b' ' | b'\t'))
        {
            return Err(unavailable());
        }
        match name.to_ascii_lowercase().as_str() {
            "content-length" if length.is_none() => {
                length = value
                    .parse::<usize>()
                    .ok()
                    .filter(|n| (1..=MAX_BODY).contains(n) && value == n.to_string());
                if length.is_none() {
                    return Err(unavailable());
                }
            }
            "content-type" if !json && value == "application/json; charset=utf-8" => json = true,
            "cache-control" if !no_store && value == "no-store" => no_store = true,
            "content-length" | "content-type" | "cache-control" | "transfer-encoding"
            | "content-encoding" => return Err(unavailable()),
            _ => {}
        }
    }
    length.filter(|_| json && no_store).ok_or_else(unavailable)
}

pub(super) struct PhaseDeadline {
    deadline: Instant,
    expires_at_ms: u64,
}

fn wall_ms() -> Result<u128> {
    Ok(SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(|_| unavailable())?
        .as_millis())
}

impl PhaseDeadline {
    pub(super) fn new(turn: Instant, expires_at_ms: u64) -> Result<Self> {
        let began = Instant::now();
        let remaining = u128::from(expires_at_ms)
            .checked_sub(wall_ms()?)
            .filter(|value| (1..=900_000).contains(value))
            .ok_or_else(unavailable)?;
        Ok(Self {
            deadline: turn
                .min(began + PHASE_LIMIT)
                .min(began + Duration::from_millis(remaining as u64)),
            expires_at_ms,
        })
    }

    pub(super) fn time_left(&self, cancelled: &AtomicBool) -> Result<Duration> {
        let left = self.deadline.saturating_duration_since(Instant::now());
        if left.is_zero()
            || cancelled.load(Ordering::Acquire)
            || wall_ms()? >= u128::from(self.expires_at_ms)
        {
            return Err(unavailable());
        }
        Ok(left)
    }
}

fn read_reply(
    stream: &mut TcpStream,
    deadline: &PhaseDeadline,
    cancelled: &AtomicBool,
) -> Result<Vec<u8>> {
    let mut raw = Vec::new();
    let mut header_end = None;
    let mut expected = None;
    loop {
        let left = deadline.time_left(cancelled)?;
        stream
            .set_read_timeout(Some(left.min(POLL_LIMIT)))
            .map_err(|_| unavailable())?;
        let mut bytes = [0; 4096];
        let count = match stream.read(&mut bytes) {
            Ok(count) => count,
            Err(error)
                if matches!(
                    error.kind(),
                    ErrorKind::Interrupted | ErrorKind::WouldBlock | ErrorKind::TimedOut
                ) =>
            {
                continue;
            }
            Err(_) => return Err(unavailable()),
        };
        if count == 0 {
            break;
        }
        raw.extend_from_slice(&bytes[..count]);
        if header_end.is_none()
            && let Some(index) = raw.windows(4).position(|bytes| bytes == b"\r\n\r\n")
        {
            if index > MAX_HEADER {
                return Err(unavailable());
            }
            header_end = Some(index + 4);
            expected = Some(index + 4 + body_length(&raw[..index])?);
        }
        if raw.len() > expected.unwrap_or(MAX_HEADER + 3) {
            return Err(unavailable());
        }
    }
    deadline.time_left(cancelled)?;
    if expected != Some(raw.len()) {
        return Err(unavailable());
    }
    Ok(raw.split_off(header_end.ok_or_else(unavailable)?))
}

pub(super) fn request(
    port: u16,
    owner: &LocalAuthority,
    scope: &Scope<'_>,
    job: &Job<'_>,
    settled: Option<Settlement<'_>>,
    proof: &str,
    deadline: &PhaseDeadline,
    cancelled: &AtomicBool,
) -> Result<AuthorityReply> {
    let valid_token = |value: &str| {
        value.len() == 43
            && value
                .bytes()
                .all(|byte| byte.is_ascii_alphanumeric() || b"-_".contains(&byte))
    };
    if port < 1024
        || !valid_token(&owner.session_token)
        || !valid_token(&owner.csrf_token)
        || job.expires_at_ms != deadline.expires_at_ms
    {
        return Err(unavailable());
    }
    // proof() already validated UUIDs, digests and the exact quoted If-Match
    // before this request can interpolate headers or the fixed endpoint path.
    let mut value = json!({"version":1,"phase":if settled.is_some(){"settle"}else{"prepare"},
        "jobId":job.job,"requestId":job.request,"publicationId":job.publication,"revisionSha256":job.revision,
        "savedDraftId":job.saved_draft,"savedRevision":job.saved_revision,"savedEditVersion":job.saved_edit_version,
        "expiresAtMs":job.expires_at_ms,"proof":proof});
    if let Some(final_stage) = settled {
        value["reservationId"] = json!(final_stage.reservation);
        value["indexSha256"] = json!(final_stage.index);
        value["bodySha256"] = json!(final_stage.body);
        value["manifestSha256"] = json!(final_stage.manifest);
        value["settlement"] = json!("complete");
    }
    let mut body = serde_json::to_vec(&value).map_err(|_| unavailable())?;
    if body.is_empty() || body.len() > MAX_BODY {
        return Err(unavailable());
    }
    let mut message = format!("POST /api/v1/tenants/{}/studio/exhibitions/{}/native-ordinary-bake HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\nOrigin: http://127.0.0.1:{port}\r\nCookie: exhibitos_local_session={}\r\nX-CSRF-Token: {}\r\nIf-Match: {}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n",
        scope.tenant, job.exhibition, owner.session_token, owner.csrf_token, job.if_match, body.len()).into_bytes();
    message.append(&mut body);
    let result = (|| {
        let mut stream = TcpStream::connect_timeout(
            &SocketAddr::from((Ipv4Addr::LOCALHOST, port)),
            deadline.time_left(cancelled)?.min(Duration::from_secs(1)),
        )
        .map_err(|_| unavailable())?;
        let mut remaining = message.as_slice();
        while !remaining.is_empty() {
            stream
                .set_write_timeout(Some(deadline.time_left(cancelled)?.min(POLL_LIMIT)))
                .map_err(|_| unavailable())?;
            let count = match stream.write(remaining) {
                Ok(count) => count,
                Err(error)
                    if matches!(
                        error.kind(),
                        ErrorKind::Interrupted | ErrorKind::WouldBlock | ErrorKind::TimedOut
                    ) =>
                {
                    continue;
                }
                Err(_) => return Err(unavailable()),
            };
            if count == 0 {
                return Err(unavailable());
            }
            remaining = &remaining[count..];
        }
        let reply = parse_reply(
            &read_reply(&mut stream, deadline, cancelled)?,
            scope,
            job,
            settled,
        )?;
        deadline.time_left(cancelled)?;
        Ok(reply)
    })();
    for byte in &mut message {
        unsafe { std::ptr::write_volatile(byte, 0) };
    }
    result
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ordinary_bake_http_requires_exact_positive_proxy_framing() {
        let valid = "HTTP/1.1 200 OK\r\ncontent-type: application/json; charset=utf-8\r\ncontent-length: 91\r\ncache-control: no-store";
        assert_eq!(body_length(valid.as_bytes()).unwrap(), 91);
        for invalid in [
            valid.replace("200 OK", "201 Created"),
            valid.replace("content-length: 91", "content-length: 4097"),
            valid.replace("content-length: 91", "content-length: 091"),
            valid.replace("no-store", "no-cache"),
            format!("{valid}\r\nContent-Length: 91"),
            format!("{valid}\r\nTransfer-Encoding: chunked"),
            format!("{valid}\r\n Location: http://127.0.0.1:1234/"),
        ] {
            assert!(body_length(invalid.as_bytes()).is_err());
        }
    }

    #[test]
    fn ordinary_bake_deadline_never_extends_the_current_turn() {
        let cancelled = AtomicBool::new(false);
        let now = wall_ms().unwrap() as u64;
        let turn = Instant::now() + Duration::from_secs(3);
        let phase = PhaseDeadline::new(turn, now + 60_000).unwrap();
        assert_eq!(phase.deadline, turn);
        assert!(phase.time_left(&cancelled).unwrap() <= Duration::from_secs(3));
        assert!(PhaseDeadline::new(turn, now).is_err());
        cancelled.store(true, Ordering::Release);
        assert!(phase.time_left(&cancelled).is_err());
    }
}
