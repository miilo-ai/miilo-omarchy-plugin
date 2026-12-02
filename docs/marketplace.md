# Marketplace registration

The existing entry is [Miilo One](https://omarchyplugins.com/plugin.html?id=io.miilo.bar).
A published GitHub release does not automatically update its verified snapshot.
Updates use the marketplace verification issue form with the exact upstream
commit, followed by maintainer review. Consult the current
[publishing guide](https://plugins.omarchy.org/publish.html).

## Release gates

Before requesting an update, qualify source and native behavior, verify published
runtime downloads and their checksums, and publish the tested source archive.
`runtime-dependencies.json` records the exact dependency assets. The required
`runtime-artifacts` check exercises the published CLI's Inbox import/list/accept
flow; it must pass independently of code-owner review overrides. The same check
runs again before tagging and publication.

The entry uses manual setup because helper and CLI binaries must be installed
separately. Preserve that disclosure in update requests. Marketplace verification
is not a security audit. Report the actual approved snapshot separately from
pending verification requests; do not claim approval based on a release alone.

The supported marketplace entry is the bar widget. Its dashboard is nested behind
that entry, not a separate declared panel.
