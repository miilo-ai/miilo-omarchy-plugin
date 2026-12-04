use serde::Deserialize;
use std::io::{self, Write};

#[derive(Deserialize)]
#[serde(tag = "type", rename_all = "snake_case", deny_unknown_fields)]
pub enum Control {
    Heartbeat { paused: bool },
    Mute,
    Unmute,
    Stop,
}
pub fn emit(value: serde_json::Value) {
    println!("{value}");
    let _ = io::stdout().flush();
}
