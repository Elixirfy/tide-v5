# Tests

See [test-release](../.agents/skills/island-test-release/SKILL.md). Use isolated fixtures/actual
Quickshell offscreen; never real notification content, real actions or device/session writes.
For notification changes run run-notifications.sh, run-notification-expiry.sh, run-state.sh,
run-shell-adapter.sh and run-input.sh for en_US/vi_VN; verify status redaction, title/body clear,
icon safety and unchanged reserve. Do not confuse offscreen with native Wayland/GPU proof.
For guard/backends/selection changes, run the applicable adversarial test from tests/README.md.
Keep failing logs and retest exact merged bytes; no measured performance claims from correctness fixtures.
For the Island-only preview switch, test strict durable bool/no-follow writes, rapid worker re-enable,
UI toggle/DND independence and unchanged reserve; no real notifications or native config writes.

For controller open-page changes run `python3 tests/test_open_page.py`; never dispatch a real panel in fixture tests.

Privacy changes: synthetic graph Node tests and actual-root isolated EN/VI
ISLAND_TEST_PRIVACY_ONLY checks, including mixed links, exclusion/denial,
active/no-placeholder layout, timer cue, hover identities, DND independence,
lock/owner/monitor registration loss, stale replies and no IPC identity.
A native PipeWire probe must use a private synthetic graph/daemon only;
never inspect the user's actual capture graph, stream metadata or contents.

## Documentation contract

For every functionality change, bug fix or architecture decision, update
relevant README.md, AGENTS.md, VERIFICATION.md and agent skills/context
with accurate behavior, usage, tests, limitations and current status before
commit/push. Every AGENTS.md we create repeats this rule. Put explanations
and notes in centralized Markdown; keep code comments minimal, preserving
safety-critical comments and non-obvious invariants. See [documentation discipline](../.agents/skills/documentation-discipline/SKILL.md).
