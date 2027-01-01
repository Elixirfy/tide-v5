# Scripts

See [backend safety](../.agents/skills/island-backends/SKILL.md) and [release checks](../.agents/skills/island-test-release/SKILL.md).
The controller transfers only after verified readiness; restore native first, keep pidfd/lock/journal
invariants. Cancel interrupted starts, verify dependencies/lock/bar again before
reporting active, and cooperate with generation-specific rollback markers. No core restart, config mutation, broad process kill or autostart. Test only mock CLIs
until a controlled approved Wayland trial.

Updater uses the same control lock; reject dirty/diverged/non-main or
partial Git checkouts, fetch only official HTTPS main, fast-forward only
after native bar confirmation and no Island instance, and run fresh
controller check. Do not auto-reactivate; no update leaves active Island
untouched. Tests use a substituted local fixture remote, never a real push.
