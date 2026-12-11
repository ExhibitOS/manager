// SPDX-License-Identifier: Apache-2.0
//! One private, read-only loopback reader owned by the native host.
use super::*;
use crate::{
    installations::native_static_export::{
        Receipt, Status, ordinary_output::Completed, owned_child_group_absent, verify_output,
    },
    native_payload::Payload,
};
use std::{
    io::{BufRead, BufReader, Read, Write},
    os::unix::process::CommandExt,
    process::{Child, ChildStdout, Command, Stdio},
    sync::mpsc,
    time::{Duration, Instant},
};

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub(super) struct Entry {
    viewer_id: String,
    url: String,
    authorization: String,
    revision_sha256: String,
}

pub(super) struct Viewer {
    id: String,
    child: Child,
}

pub(super) struct OrdinaryViewer {
    id: String,
    child: Child,
    runtime_manifest: String,
    events: Option<mpsc::Receiver<Listener>>,
    reader: Option<thread::JoinHandle<()>>,
    port: Option<u16>,
    closed: bool,
}

enum Listener {
    Ready(u16),
    Closed(u16),
}

fn unavailable() -> LifecycleError {
    err("NATIVE_STATIC_VIEWER_UNAVAILABLE")
}

fn reader_command(payload: &Payload) -> Result<Command> {
    let reader = payload.static_publication_reader()?;
    let mut command = Command::new(payload.node());
    command
        .env_clear()
        .args([
            "--input-type=module",
            "-e",
            include_str!("native_static_viewer.mjs"),
        ])
        .arg(reader)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null());
    Ok(command)
}

fn port_line(input: &mut impl BufRead, prefix: &str) -> Option<u16> {
    let mut line = String::new();
    input.take(16).read_line(&mut line).ok()?;
    let digits = line.strip_prefix(prefix)?.strip_suffix('\n')?;
    let port = digits.parse::<u16>().ok()?;
    (port >= 1024 && port.to_string() == digits).then_some(port)
}

fn ordinary_listener(output: ChildStdout, events: mpsc::Sender<Listener>) {
    let mut input = BufReader::new(output);
    let Some(port) = port_line(&mut input, "") else {
        return;
    };
    if events.send(Listener::Ready(port)).is_err() || !closed_listener(&mut input, port) {
        return;
    }
    let _ = events.send(Listener::Closed(port));
}

fn closed_listener(input: &mut impl BufRead, port: u16) -> bool {
    port_line(input, "closed ") == Some(port) && matches!(input.read(&mut [0; 1]), Ok(0))
}

fn completed_receipt<'a>(status: &'a Status, job_id: &str) -> Result<&'a Receipt> {
    status
        .receipt
        .as_ref()
        .filter(|receipt| {
            status.state == "completed"
                && status.job_id == job_id
                && status.error_code.is_none()
                && receipt.output == status.output
                && receipt.publication_id == status.publication_id
                && receipt.revision_sha256 == status.revision_sha256
        })
        .ok_or_else(|| err("NATIVE_STATIC_VIEWER_RECEIPT_INVALID"))
}

impl Viewer {
    pub fn open(payload: &Payload, status: &Status, job_id: &str) -> Result<(Self, Entry)> {
        let invalid = || err("NATIVE_STATIC_VIEWER_RECEIPT_INVALID");
        let receipt = completed_receipt(status, job_id)?;
        if &verify_output(status).map_err(|_| invalid())? != receipt {
            return Err(invalid());
        }

        Self::launch(payload, receipt)
    }

    fn launch(payload: &Payload, receipt: &Receipt) -> Result<(Self, Entry)> {
        let id = Uuid::new_v4().to_string();
        let secret = Uuid::new_v4().simple().to_string();
        let child = reader_command(payload)?
            .spawn()
            .map_err(|_| unavailable())?;
        let mut viewer = Self {
            id: id.clone(),
            child,
        };
        let input = viewer.child.stdin.as_mut().ok_or_else(unavailable)?;
        let startup = serde_json::json!({"receipt":receipt, "secret":secret});
        serde_json::to_writer(&mut *input, &startup).map_err(|_| unavailable())?;
        input.write_all(b"\n").map_err(|_| unavailable())?;
        let output = viewer.child.stdout.take().ok_or_else(unavailable)?;
        let (send, receive) = mpsc::channel();
        thread::spawn(move || {
            let mut line = String::new();
            let port = BufReader::new(output)
                .take(8)
                .read_line(&mut line)
                .ok()
                .and_then(|_| line.strip_suffix('\n'))
                .and_then(|value| value.parse::<u16>().ok())
                .filter(|port| *port >= 1024);
            let _ = send.send(port);
        });
        let port = receive
            .recv_timeout(Duration::from_secs(30))
            .ok()
            .flatten()
            .ok_or_else(unavailable)?;
        let entry = Entry {
            viewer_id: id,
            url: format!("http://127.0.0.1:{port}/index.html"),
            authorization: format!("Bearer {secret}"),
            revision_sha256: receipt.revision_sha256.clone(),
        };
        Ok((viewer, entry))
    }

    pub fn matches(&self, id: &str) -> bool {
        self.id == id
    }

    pub fn close(&mut self) -> Result<()> {
        self.child.stdin.take();
        let deadline = Instant::now() + Duration::from_secs(2);
        loop {
            if self.child.try_wait().map_err(|_| unavailable())?.is_some() {
                return Ok(());
            }
            if Instant::now() >= deadline {
                let _ = self.child.kill();
                self.child.wait().map_err(|_| unavailable())?;
                return Ok(());
            }
            thread::sleep(Duration::from_millis(20));
        }
    }
}

impl OrdinaryViewer {
    #[cfg(test)]
    pub(super) fn unconfirmed_fixture(id: String) -> Self {
        Self {
            id,
            child: Command::new("/usr/bin/true")
                .process_group(0)
                .spawn()
                .unwrap(),
            runtime_manifest: "d".repeat(64),
            events: None,
            reader: None,
            port: None,
            closed: false,
        }
    }

    pub(super) fn open(
        owned: &mut Option<Self>,
        payload: &Payload,
        controller: &InstallationController,
        token: &str,
        completed: &Completed,
        job_id: &str,
        current: &impl Fn() -> Result<()>,
    ) -> Result<Entry> {
        if owned.is_some() {
            return Err(unavailable());
        }
        current()?;
        payload.check_ordinary_bake_runtime()?;
        let runtime = payload.context();
        let (receipt, shadow) =
            completed.viewer_input(controller, token, job_id, &runtime.manifest_sha256, current)?;
        let id = Uuid::new_v4().to_string();
        let secret = Uuid::new_v4().simple().to_string();
        let child = reader_command(payload)?
            .process_group(0)
            .spawn()
            .map_err(|_| unavailable())?;
        // Park the original child before sending any startup bytes. Failure
        // after spawn retains this reservation and cannot open another one.
        *owned = Some(Self {
            id: id.clone(),
            child,
            runtime_manifest: runtime.manifest_sha256,
            events: None,
            reader: None,
            port: None,
            closed: false,
        });
        let owned = owned.as_mut().ok_or_else(unavailable)?;
        let input = owned.child.stdin.as_mut().ok_or_else(unavailable)?;
        let startup =
            serde_json::json!({"receipt":receipt,"secret":secret,"ordinaryShadow":shadow});
        serde_json::to_writer(&mut *input, &startup).map_err(|_| unavailable())?;
        input.write_all(b"\n").map_err(|_| unavailable())?;
        let output = owned.child.stdout.take().ok_or_else(unavailable)?;
        let (send, receive) = mpsc::channel();
        owned.reader = Some(
            thread::Builder::new()
                .name("ordinary-viewer-listener".into())
                .spawn(move || ordinary_listener(output, send))
                .map_err(|_| unavailable())?,
        );
        owned.events = Some(receive);
        let event = owned
            .events
            .as_ref()
            .ok_or_else(unavailable)?
            .recv_timeout(Duration::from_secs(30))
            .map_err(|_| unavailable())?;
        let Listener::Ready(port) = event else {
            return Err(unavailable());
        };
        owned.port = Some(port);
        current()?;
        Ok(Entry {
            viewer_id: id,
            url: format!("http://127.0.0.1:{port}/index.html"),
            authorization: format!("Bearer {secret}"),
            revision_sha256: receipt.revision_sha256.clone(),
        })
    }

    pub(super) fn matches(&self, id: &str) -> bool {
        self.id == id
    }

    pub(super) fn runtime_manifest(&self) -> &str {
        &self.runtime_manifest
    }

    pub(super) fn return_on_disconnect(&mut self) {
        if self.close().is_ok() {
            return;
        }
        // The authorized pipe EOF has already been sent. A missing or
        // malformed close receipt cannot acknowledge Close. Keep the original
        // process owner while its group or stdout reader is still live.
        loop {
            if matches!(self.child.try_wait(), Ok(Some(_)))
                && owned_child_group_absent(self.child.id())
                && self
                    .reader
                    .as_ref()
                    .is_none_or(thread::JoinHandle::is_finished)
            {
                if let Some(reader) = self.reader.take() {
                    let _ = reader.join();
                }
                return;
            }
            thread::sleep(Duration::from_millis(100));
        }
    }

    pub(super) fn close(&mut self) -> Result<()> {
        let held = || err("NATIVE_STATIC_STOP_PENDING");
        self.child.stdin.take();
        let deadline = Instant::now() + Duration::from_secs(2);
        if !self.closed {
            let events = self.events.as_ref().ok_or_else(held)?;
            if self.port.is_none()
                && let Listener::Ready(port) = events
                    .recv_timeout(deadline.saturating_duration_since(Instant::now()))
                    .map_err(|_| held())?
            {
                self.port = Some(port);
            }
            match events
                .recv_timeout(deadline.saturating_duration_since(Instant::now()))
                .map_err(|_| held())?
            {
                Listener::Closed(port) if self.port == Some(port) => self.closed = true,
                _ => return Err(held()),
            }
        }
        if let Some(reader) = self.reader.take() {
            reader.join().map_err(|_| held())?;
        }
        loop {
            if let Some(exit) = self.child.try_wait().map_err(|_| held())? {
                if !exit.success() {
                    return Err(held());
                }
                if owned_child_group_absent(self.child.id()) {
                    return Ok(());
                }
            }
            if Instant::now() >= deadline {
                return Err(held());
            }
            thread::sleep(Duration::from_millis(20));
        }
    }
}

impl Drop for Viewer {
    fn drop(&mut self) {
        let _ = self.close();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ordinary_listener_return_requires_the_startup_port_then_eof() {
        use std::io::Cursor;
        assert!(!closed_listener(&mut Cursor::new(b""), 43210));

        let mut original = Cursor::new(b"43210\nclosed 43210\n");
        assert_eq!(port_line(&mut original, ""), Some(43210));
        assert!(closed_listener(&mut original, 43210));
        assert!(!closed_listener(&mut Cursor::new(b"closed 43211\n"), 43210));
        assert!(!closed_listener(
            &mut Cursor::new(b"closed 43210\nextra"),
            43210
        ));
        assert!(!closed_listener(&mut Cursor::new(b"closed 43210"), 43210));
        assert!(!closed_listener(
            &mut Cursor::new(b"closed 043210\n"),
            43210
        ));
    }

    #[test]
    fn preview_requires_the_same_completed_job_and_receipted_revision() {
        let receipt = Receipt {
            publication_id: Uuid::new_v4().to_string(),
            revision_sha256: "a".repeat(64),
            index_sha256: "b".repeat(64),
            manifest_sha256: "c".repeat(64),
            files: 2,
            bytes: 42,
            output: PathBuf::from("/exports/contained"),
            indirect_bake: None,
        };
        let mut status = Status {
            format: 1,
            job_id: Uuid::new_v4().to_string(),
            workspace_id: Uuid::new_v4().to_string(),
            tenant_id: Uuid::new_v4().to_string(),
            principal_id: Uuid::new_v4().to_string(),
            publication_id: receipt.publication_id.clone(),
            revision_sha256: receipt.revision_sha256.clone(),
            output: receipt.output.clone(),
            output_parent_identity: None,
            state: "completed".into(),
            private_editor: false,
            room_indirect: None,
            room_indirect_binding: None,
            receipt: Some(receipt),
            error_code: None,
        };
        assert!(completed_receipt(&status, &status.job_id).is_ok());
        assert!(completed_receipt(&status, &Uuid::new_v4().to_string()).is_err());
        status.output = PathBuf::from("/exports/different");
        assert!(completed_receipt(&status, &status.job_id).is_err());
        status.output = status.receipt.as_ref().unwrap().output.clone();
        status.revision_sha256 = "d".repeat(64);
        assert!(completed_receipt(&status, &status.job_id).is_err());
        status.revision_sha256 = status.receipt.as_ref().unwrap().revision_sha256.clone();
        status.state = "running".into();
        assert!(completed_receipt(&status, &status.job_id).is_err());
    }
}
