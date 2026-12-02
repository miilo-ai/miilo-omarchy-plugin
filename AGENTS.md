# Miilo Omarchy plugin

Read `docs/omarchy-integration-guide.md` before editing. Keep authored modules
small; no lazy imports. The vendored renderer is an attributed exception to file
size preferences. Preserve its notices. Avoid forked domain/provider logic.
Never commit credentials, private transcript content or personal machine paths.
Never start another Quickshell instance from a native plugin. No privileged
installer or implicit enrollment. Keep state/logs outside the plugin checkout.
Do not delete legacy widgets or user configuration during this migration.
Record native evidence honestly; portable source checks cannot prove shell load.
Keep owner-specific plans, migration logs and machine-specific validation records
outside this source repository. Use synthetic fixtures and generic paths in
product documentation and tests. Never stage build outputs or runtime artifacts.
Do not publish, change visibility or submit to the marketplace without owner approval.

Work on succinct `feat/<topic>`, `fix/<topic>` or `chore/<topic>` branches.
Keep new implementation and testing commits off `main`; preserve other agents'
work and reconcile branches deliberately when integration is requested.

For local build/update/relaunch work, read `skills/miilo-desktop/SKILL.md` and use
`tools/dev-relaunch.sh`. This workflow preserves the canonical native layout;
the legacy widgets installer does not install the native crew UI. The skill
does not override the active filesystem, network or desktop-socket permissions.

Before changing QML text, renderer imports or display controls, read
`docs/omarchy-integration-guide.md`. Untrusted display strings must use explicit
plain-text rendering. Run source guards and the native positive-control network
canary; preserve the shared renderer fix and vendored patch/hash provenance.

For renderer changes, follow `docs/omarchy-integration-guide.md`, including the
plain-text canary, retained-clock and static-scroll regression gates.

Navigation alignment is a required regression gate. Use the shared
`NavigationHeader` for back-button/title rows. Icons and title items must share
one vertical center through layout alignment, with single-line title metrics;
never compensate using per-screen y offsets or padding guesses. Check every
navigation flow at narrow/wide widths and supported text scales. UI review is
incomplete until native geometry tests and the visible installed screen agree.
Keep theme, controls-side and accessibility behavior consistent across screens.

Runtime dependency availability is a merge and release requirement. Keep
`runtime-dependencies.json` synchronized with installer requirements. The required
`runtime-artifacts` check must download published binaries, verify checksums and
exercise Inbox behavior; source checkouts and version strings are insufficient.
Do not bypass or remove this check to unblock a release. Publish and qualify the
missing dependency first, then rerun the gate against the unchanged candidate.
