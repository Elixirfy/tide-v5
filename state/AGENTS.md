# State

See [architecture](../.agents/skills/island-architecture/SKILL.md). IslandState owns base mode,
pointer/pin, OSD/notification priority and TTL. Keep one ephemeral preview, never a content queue;
clear app/title/body/icon on close, unsafe, dismissal, explicit page or expiry. No new base
notification mode or content IPC. Workspace keys and successful Control Center preview toggle keyboard activity defer idle dismissal
without making either panel permanently pinned; Esc during destination reveal still cancels.
Theme/Wallpaper return to their actual parent (launcher or overview); direct shortcut from desktop
returns collapsed. Returning to overview outside the pointer gets bounded entry grace.
Direct shortcut open is idempotent.
Fast Escape during reveal still collapses, hover overview must not steal keyboard focus.

Active capture hover opens overview directly even with optional peek enabled;
inactive hover behavior stays unchanged. Do not create a competing privacy
mode, pin it or override explicit navigation, OSD and notification priority.

## Documentation contract

For every functionality change, bug fix or architecture decision, update
relevant README.md, AGENTS.md, VERIFICATION.md and agent skills/context
with accurate behavior, usage, tests, limitations and current status before
commit/push. Every AGENTS.md we create repeats this rule. Put explanations
and notes in centralized Markdown; keep code comments minimal, preserving
safety-critical comments and non-obvious invariants. See [documentation discipline](../.agents/skills/documentation-discipline/SKILL.md).
