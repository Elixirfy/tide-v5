# Scripts

See [backend safety](../.agents/skills/island-backends/SKILL.md) and [release checks](../.agents/skills/island-test-release/SKILL.md).
The controller transfers only after verified readiness; restore native first, keep pidfd/lock/journal
invariants. Cancel interrupted starts, verify dependencies/lock/bar again before
reporting active, and cooperate with generation-specific rollback markers. No core restart, config mutation, broad process kill or autostart. Test only mock CLIs
until a controlled approved Wayland trial.
