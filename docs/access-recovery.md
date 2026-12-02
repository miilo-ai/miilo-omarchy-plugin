# Access recovery

The native UI can use an optional credential-readiness adapter. It never reads
passwords or stored credential values. Set `MIILO_ACCESS_HELPER` in the existing
shell process environment to an absolute executable path, or create
`$XDG_CONFIG_HOME/miilo/access.json` (default `~/.config/miilo/access.json`)
with `{"schemaVersion":1,"helper":"/absolute/path/to/helper"}`. The file is
watched, so configuration does not depend on shell environment inheritance or
a full desktop restart. The environment override takes precedence. Configuration is an
owner-controlled local integration; provider names and service identities do not
belong in the public plugin.

The adapter is invoked directly with an argument array, never through a shell:

- `status`: return a JSON object with `schemaVersion: 1` and `state` equal to
  `ready`, `locked`, or `unavailable`. Return only readiness, no secrets or logs.
  `ready` means dependent access is prepared, not merely that a store is unlocked.
- `unlock`: request one native operating-system dialog and wait for completion or
  cancellation. Prepare existing dependent access after success. Do not enroll
  providers or start agent work. Its stdout is ignored; readiness is rechecked.

Checks run every 15 seconds while the desktop session is unlocked. A transition
to ready refreshes observations; opening the dashboard also refreshes them.
Canceled unlocks remain locked and do not generate another automatic prompt.
Adapters have a six-second status deadline and a five-minute interactive deadline.
A failed adapter never reports ready. Without an adapter, normal configured
observation still works and the generic connection/retry notice remains available.

Previously observed system names remain in memory during an empty degraded feed.
They are explicitly historical context, not clickable work or action authority.
Current snapshots, including empty successful snapshots, remain authoritative.
No task payload or credential is persisted by this feature.

This does not implement OS password handoff. Automatic desktop login does not
supply a password to encrypted credential storage. Qualify a supported login/PAM
or encrypted-boot integration independently; never store an unlock password or
remove keyring encryption to make the indicator green.

## Normal login experience

The acceptance criterion is prepared access at the authenticated desktop, without
secondary application authentication during normal use. Adapter setup must use an
appropriate OS-managed credential backend. A correctly integrated login keyring
is one option. Compatible systemd installations also support user-scoped encrypted
service credentials, including TPM/host protection where available, without
changing encrypted boot. Qualify the selected backend on the actual platform;
never downgrade encryption silently when capabilities are missing. The readiness
adapter reports when preparation has completed; the UI does not implement or
weaken the underlying authentication policy.
