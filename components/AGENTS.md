# Components

See [root AGENTS](../AGENTS.md) and [interaction](../.agents/skills/island-interaction/SKILL.md).
Render under the single IslandShell; no standalone notification window or dynamic reserve.
Notification: icon from trusted resolved DesktopEntry, plain native summary/body, no visible
app label or invented sender. Preview summary/body share the idle clock display font, size, DemiBold
weight and letter spacing; TextMetrics bind the rendered label fonts. Preserve
title one line, body up to two, fixed 78px height.
TextMetrics sizes width independently of layout; hide content
immediately on exit. Preserve picker motion and stable input masks. Keyboard targets use stable UUID/app ID;
never activate a shifted model index after asynchronous removal/reorder. Wallpaper
carousel reconciles the fresh ordered paths directly on native refresh, rebases
when topology changes, and preserves ongoing glide for identical order. Never
use stale derived selection in a model-change handler or commit a visual index.
Control Center's Island preview switch binds NotificationPreference only; native DND stays separate.
Keep the row keyboard/focus accessible, localized and within the existing fixed panel geometry.
Overview exposes labeled internal Search/Wallpaper/Theme/Timer/Controls (responsive stacked
labels at compact widths), mini workspace when needed. Launcher tools opt in to keyboard
focus; native links bear ↗ and never masquerade as internal navigation. In independent
notification mode history and DND stay internal even while the client initializes.
Honor Theme small/label/body text sizes; preserve carousel fog and motion.

Independent notification mode is explicit and process-scoped: keep normal mode's
Noctalia preview untouched, lazy-create own QML client only when the guarded
launch authorizes it. The preview toggle suppresses presentation, not daemon
ownership. Own DND/history are separate from Noctalia. History opens in the
existing Control Center, disappears on close/unsafe gate, and only invokes an
active record's matching revision. Never send notification content through IPC
status, argv, logs or automatic network/image fetches. Root and client tests use
only synthetic private stdio, no real notification bus.

Privacy dots share the collapsed/peek pill: width of zero at zero active
captures, clamp to output and avoid clock/timer overlap. Hover reveals
active-only overview rows with accessible kind icons/labels, contrasting
colors and gated plain-text app identity. No empty row, separate popup,
reserve change, app name outside hovered unlocked overview or fabricated
call information. Keep existing page/notification priorities.

## Documentation contract

For every functionality change, bug fix or architecture decision, update
relevant README.md, AGENTS.md, VERIFICATION.md and agent skills/context
with accurate behavior, usage, tests, limitations and current status before
commit/push. Every AGENTS.md we create repeats this rule. Put explanations
and notes in centralized Markdown; keep code comments minimal, preserving
safety-critical comments and non-obvious invariants. See [documentation discipline](../.agents/skills/documentation-discipline/SKILL.md).
