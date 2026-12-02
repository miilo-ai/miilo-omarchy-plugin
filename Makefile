.PHONY: check check-native check-typography
check: check-preview-toolchain
	node tools/check-repository-hygiene.cjs
	node --test tools/repository-hygiene.test.cjs
	node tools/test-render-invalidation.cjs
	node tools/check-no-python.cjs
	node --test tools/no-python.test.cjs
	node tools/check.cjs
	node --test tests/*.test.mjs tools/speech-queue.test.cjs
	bash -n uninstall.sh tools/check-native.sh
	bash -n tools/test-typography.sh
	bash -n tools/dev-relaunch.sh tools/install-dev-skill.sh
	bash -n tools/shell-lifecycle.sh
	bash -n tools/test-configuration.sh
	bash -n tools/qualify-user-config.sh
	bash -n tools/cargo-auth.sh
	bash tools/test-cargo-auth.sh

check-typography: check-plain-text
	bash tools/test-typography.sh
	bash tools/test-configuration.sh

check-native: check check-dictation check-live check-voice check-host-theme
	bash tools/check-native.sh

.PHONY: render-design
render-design:
	node tools/render-crew.cjs

.PHONY: check-canvas-clock
check-canvas-clock:
	node tools/test-canvas-clock.cjs

check-typography: check-canvas-clock

.PHONY: check-dictation
check-dictation:
	bash tools/test-native-dictation.sh
.PHONY: check-plain-text
check-plain-text:
	node tools/test-plain-text.cjs

.PHONY: benchmark-rendering
benchmark-rendering:
	node tools/benchmark-native-rendering.cjs

.PHONY: check-preview-toolchain check-preview
check-preview-toolchain:
	node tools/check-preview-toolchain.cjs
	node --test tools/preview-toolchain.test.cjs
	cargo fmt --manifest-path tools/qt-preview/Cargo.toml --check
	cargo test --locked --manifest-path tools/qt-preview/Cargo.toml
	cargo clippy --locked --manifest-path tools/qt-preview/Cargo.toml --all-targets -- -D warnings

check-preview: check-preview-toolchain
	node --test tools/preview-capture.test.cjs

.PHONY: check-brand
check-brand:
	QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software qmltestrunner -input tests/brand -o -,txt

.PHONY: check-live
check-live:
	cargo fmt --manifest-path tools/live-monitor/Cargo.toml --check
	cargo test --locked --manifest-path tools/live-monitor/Cargo.toml
	cargo clippy --locked --manifest-path tools/live-monitor/Cargo.toml --all-targets -- -D warnings

.PHONY: check-voice
check-voice:
	cargo fmt --manifest-path tools/voice-session/Cargo.toml --check
	cargo test --locked --manifest-path tools/voice-session/Cargo.toml
	cargo clippy --locked --manifest-path tools/voice-session/Cargo.toml --all-targets -- -D warnings

.PHONY: check-host-theme
check-host-theme:
	bash tools/test-host-theme.sh

.PHONY: check-intake
check-intake:
	bash tools/test-intake.sh

.PHONY: check-intake-runtime
check-intake-runtime:
	bash tools/test-intake-runtime.sh "$(MIILO_INTAKE_TEST_CLI)"

.PHONY: check-stability check-surface-lifecycle
check-surface-lifecycle:
	node tools/test-surface-lifecycle.cjs

check-stability: check-surface-lifecycle
	node tools/test-stability.cjs

check-native: check-stability

.PHONY: check-access-recovery
check-access-recovery:
	node tools/test-access-recovery.cjs

check-native: check-access-recovery
