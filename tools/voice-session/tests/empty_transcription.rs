use miilo_voice_session::adapters::transcription::Request;
use std::{
    fs,
    os::unix::fs::PermissionsExt,
    process::Command,
    time::{Duration, Instant},
};

#[test]
fn empty_speech_is_a_completed_turn_not_a_fatal_transport_error() {
    if std::env::var_os("MIILO_EMPTY_TRANSCRIPTION").is_some() {
        let mut request = Request::start(&[0; 1600], 1).unwrap();
        let deadline = Instant::now() + Duration::from_secs(5);
        loop {
            if let Some(text) = request
                .poll()
                .expect("empty speech must not terminate the session")
            {
                assert!(text.is_empty());
                return;
            }
            assert!(Instant::now() < deadline);
            std::thread::sleep(Duration::from_millis(20));
        }
    }
    let directory = tempfile::tempdir().unwrap();
    let script = directory.path().join("superwhisper");
    fs::write(&script, r#"#!/bin/sh
case "$1" in
transcribe)
    touch "$MIILO_EMPTY_TRANSCRIPTION/submitted"
    printf '%s\n' '{"session_id":7}' ;;
status)
    if test -f "$MIILO_EMPTY_TRANSCRIPTION/submitted"; then
        printf '%s\n' '{"ready":true,"phase":"idle","session_id":7,"last":{"session_id":7,"text":""}}'
    else
        printf '%s\n' '{"ready":true,"phase":"idle"}'
    fi ;;
*) exit 2 ;;
esac
"#).unwrap();
    fs::set_permissions(&script, fs::Permissions::from_mode(0o700)).unwrap();
    let path = std::env::join_paths(std::iter::once(directory.path().to_path_buf()).chain(
        std::env::split_paths(&std::env::var_os("PATH").unwrap_or_default()),
    ))
    .unwrap();
    let output = Command::new(std::env::current_exe().unwrap())
        .args([
            "--exact",
            "empty_speech_is_a_completed_turn_not_a_fatal_transport_error",
        ])
        .env("MIILO_EMPTY_TRANSCRIPTION", directory.path())
        .env("PATH", path)
        .output()
        .unwrap();
    assert!(
        output.status.success(),
        "{}",
        String::from_utf8_lossy(&output.stderr)
    );
}
