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

`scripts/tide-launch` is an install-once external wrapper, not part of
the running checkout. Preserve the fixed executable path
`scripts/tide-island` and its `update` (zero only on safe success/no-op)
and `start` (idempotent guarded activation) CLI contracts for older
wrappers. Wrapper performs a fresh exec after update; never launch on
update failure. Explicit wrapper invocation authorizes start; controller
update alone must remain update-only.

Independent notification mode is explicit only (`start --independent-notifications`): the native daemon must already be disabled by user action and FDO name vacant. Default start scrubs the mode environment. Never mutate native notification config, auto-enable it, forcibly replace bus owners or launch a competing daemon to recover. Require exact receiver child identity + D-Bus owner PID, check config and identity at startup and health, and stop only exact Island process; the receiver is parent-death-bound. Native bar restoration remains automatic; native notification handback is explicit.

`tide-island open-page PAGE` opens only the allowlisted internal QML page
of the exact active managed checkout, under the control lock. Validate
the live journal, child/guard/sentinel identity, session, ready status
and unlocked native state. Never start, stop, update or fall back to a
Noctalia panel; repeated requests are idempotent and the CLI is stable.
Optional `tide-shortcuts` is a render-only, hidden KDE desktop service entry.
Follow SHORTCUTS.md preflight, exact-path commands, native readback and
byte-checked removal. Never install/overwrite global assignments implicitly.

External launcher accepts only an optional explicit `--independent-notifications` flag and forwards it to both update and fresh start. No durable auto mode choice. Mode-aware update may stop only exact active independent guard/child/receiver, with native config false and verified owner, after Git fast-forward/clean checks. Confirm native bar visible and FDO name free before checkout mutation; use fresh independent check and never mutate native notification config. Default/old launcher must refuse active independent mode and never silently switch.

Autostart is a separate explicit independent-mode KineticWE user unit. No Git/network/update at login and no native configuration writes. The session target starts before the native shell, so Type=simple readiness must be asynchronous and bounded; never add a synchronous oneshot readiness or dependency that blocks target completion. Verify desktop identity, runtime socket/compositor PID and KWin owner, current native shell session, native policy and vacant FDO name. One guarded start only; hold own cgroup through guard/sentinel recovery, never adopt manual/external Tide or initiate restart loops. Unit shutdown stops only exact same-generation own cgroup guard under the controller control lock if session remains alive, never by a separate generic stop command. Recheck cancellation and session before/after launching the direct frontend. Only a stamped prior-session restore journal with no live processes or pending launch/transfer permits ordinary controller stale recovery.

## Documentation contract

For every functionality change, bug fix or architecture decision, update
relevant README.md, AGENTS.md, VERIFICATION.md and agent skills/context
with accurate behavior, usage, tests, limitations and current status before
commit/push. Every AGENTS.md we create repeats this rule. Put explanations
and notes in centralized Markdown; keep code comments minimal, preserving
safety-critical comments and non-obvious invariants. See [documentation discipline](../.agents/skills/documentation-discipline/SKILL.md).

A stamped prior-session activation with live/pending recovery can overlap login: wait within the existing readiness deadline without signaling it. Never wait/adopt a current-session or ambiguous activation. Only ordinary controller recovery may retire a settled, distinct prior journal.
