#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
scratch=$(mktemp -d /tmp/miilo-intake-qml.XXXXXX)
trap 'rm -rf -- "$scratch"' EXIT
mkdir -m 700 "$scratch/runtime" "$scratch/config"
mkdir -p "$scratch/config/miilo-one"
printf '[Intake]\nhandoffConfirmation=direct\n' > "$scratch/config/miilo-one/intake.ini"
for fixture in Inbox Handoff IntakeTransport; do
cat > "$scratch/shell.qml" <<QML
import Quickshell
import "file:$root/tests/typography" as Tests
ShellRoot { FloatingWindow { implicitWidth: 650; implicitHeight: 600; Tests.Test${fixture} {} } }
QML
for pass in 0 1; do
  if ! env -u WAYLAND_DISPLAY XDG_RUNTIME_DIR="$scratch/runtime" XDG_CONFIG_HOME="$scratch/config" MIILO_INTAKE_PERSIST_CHECK="$pass" \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME=basic QT_QUICK_CONTROLS_STYLE=Basic \
    timeout 25s quickshell -p "$scratch/shell.qml" --no-color > "$scratch/result" 2>&1; then
    cat "$scratch/result"
    exit 1
  fi
  cat "$scratch/result"
  case "$fixture" in Inbox) sentinel=INBOX;; Handoff) sentinel=HANDOFF;; IntakeTransport) sentinel=TRANSPORT;; esac
  rg -q "MIILO_${sentinel}_OK" "$scratch/result"
  ! rg -q 'MIILO_INBOX_FAILED|MIILO_HANDOFF_FAILED|MIILO_TRANSPORT_FAILED|TypeError|ReferenceError|Cannot assign|Binding loop|recursive rearrange|Failed to load configuration|Failed to initialize QSettings' "$scratch/result"
  test -f "$scratch/config/miilo-one/intake.ini"
done
done
