# Inbox

Inbox requires plugin 0.6.0 and published CLI 0.6.0 or the exact versions
recorded by the release runtime contract. Dependencies are installed separately.

Click the mail icon beside the Miilo face to open Inbox. Use the back arrow beside **Inbox** (or Escape)
to return to the robot view. Each compact task row places a status badge beside
the ticket title. Icon buttons open the ticket, accept it or request a Factory
handoff, and expand details; each has a tooltip and accessible name.
The details control expands the summary, unavailable reason, linked work and ownership,
Later and Dismiss controls. Accept, Handoff and other provider actions that request explicit confirmation follow the same saved interaction policy described below.

The active list excludes normalized completed/cancelled work, resolved source
items, dismissed/deferred decisions and stale undispatched entries. Running work
remains visible when its source is unavailable. This is a presentation filter;
stored history is retained and raw provider status names do not authorize or
hide work. Deferred tasks return when the backend makes them pending again.

Under Settings → Intake, choose an owner-only
Unix socket or an authenticated HTTP(S) endpoint. You can connect your own
Miilo-compatible backend or use the CLI manual inbox. No particular organization,
issue tracker or factory is required. See the CLI's docs/intake.md for setup and
the SDK's docs/intake.md for the interoperable contracts.

The socket path or endpoint/credential-file reference persists across sessions;
the plugin does not copy credential contents into settings. Only the backend
can authorize actions. Unknown metadata versions, stale snapshots and unavailable
actions do not enable decision buttons.

Accept, Later and Dismiss use the same advertised actions as typed or dictated
requests. Say or type `accept TASK-42`, `dismiss TASK-42` or `later TASK-42` using
the source identifier or exact title. `accept` alone works only when exactly one
matching available task exists. Ambiguous requests ask which task. Later currently
defers four hours; it does not change the source-discovery schedule. Dismiss does
not cancel execution or close an upstream issue.

Use the existing Miilo face to open the composer or arm the configured voice
session. Intake interpretation runs locally before any model request; ambiguous
matches are not converted into execution authority. Recognized typed decisions do
not require sharing task context with a model. Voice uses the existing configured
capture/VAD session, mute and lock behavior. It does not start another microphone
or enable listening by itself.

Optional arrival speech is off by default. When enabled it announces only a count
while the configured voice session is armed, unlocked and available. Decision
feedback can use that same active playback path. Seen item revisions are deduped
in settings. This is not an operating-system push service when the plugin is not
running, and it does not promise speech while muted or locked.

If an action response is lost, refresh the inbox or use Retry same request. The
retry retains the original request identity, revision, timestamp and input. It
must not be replaced with a newly generated acceptance. Changing the configured
connection invalidates old replies and retry bindings.

Native component tests and the repository plain-text network canary exercise the
rendering boundary. Full installed-shell, physical dictation/playback and real
factory/source transitions require their own qualification before release.

## Reproduce the local runtime test

On a Linux development machine with Quickshell and a compatible Miilo CLI build:

```sh
bash tools/test-intake.sh
bash tools/test-intake-runtime.sh /absolute/path/to/miilo
```

The first test checks the component and settings persistence across two shell
launches. The second starts a real manual inbox and private socket, reads it
through the actual controller and verifies ownership changes plus a queued
handoff and a separate acceptance for each confirmation mode, using a fresh server/state for each mode. It uses an isolated configuration and cleans
up its server/state. It does not replace your installed plugin, record audio,
connect a model or execute an agent task.

## Action confirmation

Choose **Settings → Intake → Action confirmation**. The selection is saved under
`[Intake]` as `actionConfirmation` in `miilo-one/intake.ini` within the user's
configuration directory. This setting defaults to Click to confirm. The old
`handoffConfirmation` preference is not read or imported: Direct action requires
an explicit selection in this control.

- `click` (**Click to confirm**, the default): a typed or dictated action stages
  the task; click **Confirm acceptance** or **Confirm handoff** in Inbox to proceed.
- `spoken` (**Spoken confirmation**): Miilo names the task and waits for a separate
  turn such as `confirm acceptance TASK-42` or `confirm handoff TASK-42`. A deliberate typed confirmation or the
  Inbox button also works. Say `cancel handoff` to discard the staged request.
- `direct` (**Direct action**, explicit opt-in): an unambiguous action command
  performs the advertised action immediately, including acceptance, without a second confirmation.
  Dictation still comes through the existing active, unlocked voice conversation.

Missing or unsupported configuration values fall back to `click`. A pending
confirmation lasts one minute and binds the provider, task and source revisions.
Changing the mode, connection or task, losing the advertised action, muting or
ending voice capture, locking the session or closing the dashboard discards it.
Changing the mode never dispatches an already-staged task automatically.
A confirmation names the pending action as well as its task: confirming a handoff
cannot confirm an acceptance, and an unavailable or changed action cannot proceed.

These are local interaction choices. They do not override provider authorization,
unsupported confirmation requirements, required inputs, execution limits or
idempotency. Retrying an outcome-unknown request retains the original approved
request identity rather than generating a new handoff.

The native intake suite exercises all modes through the actual controller with
harmless echo processes and checks persistence across isolated shell launches.
It also covers the shared settings control and the voice-session lifecycle
adapter. It does not record audio or launch a Factory job.

## Development HTTP connections

Localhost HTTP and Unix sockets work without certificates or an opt-in. For a
remote HTTP endpoint, Settings → Intake defaults to blocking the connection
before the CLI starts. HTTPS is accepted without this development exception.

Enable **Allow unencrypted HTTP** to use the selected endpoint without setting up
certificates, a VPN or a tunnel. This supports private agents, LAN factories and
local development servers. Credentials and traffic can be read on an unencrypted
network; choose the exception deliberately for a development connection you trust.

Consent is saved as the exact endpoint string in `unencryptedHttpEndpoint`, not a
global permission for private IP ranges. A different host, port or path does not
inherit it; switching the toggle off revokes it. Changing connection settings
also clears pending decisions and retries. Malformed URLs, inline credentials,
queries and fragments are rejected even with the exception enabled. Credential
contents remain outside plugin settings. The pinned client does not follow
redirects. This is the plugin connection policy, not a claim that every network
using a private address is encrypted.
