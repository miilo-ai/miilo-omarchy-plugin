# Native stability qualification

A source-check pass does not establish long-running graphics stability. Qualify
memory retention, object lifecycle and physical graphics separately.

## Automated native checks

On Linux with Quickshell, QtTest and Node 22 or newer:

```sh
make check-stability
```

This uses isolated configuration, state and runtime directories with software
rendering. It neither starts a second live desktop shell nor opens accounts,
models, microphones or agent actions. Temporary data is removed when it ends.

The surface-lifecycle fixture verifies normal deferred initialization, then
reloads and destroys surfaces before deferred work executes. Runtime errors,
invalid contexts and recursive layouts fail the check. Deferred initialization
belongs to the surface through an owned timer, so destruction cancels it.

The retention fixture updates synthetic observations, changes sizes and visibility,
and reloads the actual native surface. It records process RSS and visual-item
counts at equivalent scene checkpoints. Collection occurs at the warm baseline
and at the final checkpoint; ordinary collection runs between them. The default
600-cycle check requires stable visual counts and no more than 32 MiB of
post-collection RSS growth. RSS includes the whole isolated process; it is not a
JavaScript heap measurement. Visual counts do not cover every Qt native object.

For a longer qualification, use a multiple of 200 cycles, up to 20,000:

```sh
systemd-run --user --scope --quiet -p MemoryMax=768M -p CPUQuota=100% \
  env MIILO_STABILITY_CYCLES=6000 MIILO_STABILITY_DELAY_MS=50 \
  node tools/test-stability.cjs
```

An optional absolute `MIILO_STABILITY_REPORT` path stores structured samples.
Keep machine-specific reports and real observations outside the source tree.
A passing test bounds retention for that workload and duration. It does not prove
absence of all leaks, GPU driver faults or multi-hour failures. Physical graphics
qualification must record hardware, driver/kernel versions, duration, memory/GPU
telemetry and any errors; synthetic software results cannot substitute for it.

## Coherent development updates

The installer validates source and binary versions before updating. It stages a
complete verified tree outside the shell's watched plugin directory, preserving
legacy files, then publishes it through directory renames. A failed publication
restores the old directory; if restoration also fails, the old tree is retained
with an explicit recovery path. This avoids per-file mixed-version exposure.
Directory replacement is not a claim of a transaction across every binary,
filesystem failure or power interruption. Backups remain the recovery source.
