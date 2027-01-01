# Tide Island — project instructions

A single Quickshell/QML Dynamic Island for Fedora 45, KineticWE (KWin fork),
Wayland, Quickshell 0.3.2 and Noctalia-kwe 5.8.0. The current preview is
developed offline; the user's existing Tide/Accordion and desktop session
remain the rollback. Check the installed versions before changing a backend.

## Local skills

Read the relevant project skill and the module's own AGENTS.md, not
every document:

- [island-architecture](.agents/skills/island-architecture/SKILL.md): source
  layout, state, services, IPC, adding modes.
- [island-interaction](.agents/skills/island-interaction/SKILL.md): layout,
  input, animation, keyboard selection, locale, live palette and performance.
- [island-backends](.agents/skills/island-backends/SKILL.md): real KWin and
  Noctalia integrations, notification privacy, action safety.
- [island-test-release](.agents/skills/island-test-release/SKILL.md):
  reproducible tests, cloud limits, packaging, real-session trial/rollback.
- [documentation-discipline](.agents/skills/documentation-discipline/SKILL.md):
  synchronize behavior, usage, test evidence, limits and current status
  before every commit or push.

## Non-negotiable project invariants

- One stable top PanelWindow, one animated/clipped pill, one shared clock.
  Fixed compact exclusive zone (42 logical px by default: 40px pill bottom + 2px clearance).
  Keep the input Region bound to the visible pill; no fullscreen input
  capture or moving reserve when morphing.
- One state owner. Explicit panels/keyboard interactions beat passive
  OSD/notification, release focus when closed. Theme/wallpaper keyboard
  and scroll selection only previews; Enter/Apply commits, Esc/back
  cancels. Noctalia is the real source of truth, including external
  wallpaper/theme changes. Retain selected workspace/app stable IDs across
  catalog changes; a removed target is not another target. Escape works during
  morph as well as after reveal. Labeled overview/launcher controls open
  internal pages; explicit ↗ native handoffs alone shrink to Noctalia.
  The guarded open-page command targets only the active owned instance.
  Follow system locale, font and live palette.
- Managed bar transfer uses `scripts/tide-island`: never hide the native
  bar before verified owned readiness, never stop a working Island before
  native restoration is confirmed, never auto-restart core services.
  Cancel interrupted startup, revalidate after native hide, reject stale or
  corrupt journals without signaling unrelated PIDs. Stop/rollback before
  updating the active checkout; recheck compatibility and start only
  on explicit user action. Preserve the stable executable
  `scripts/tide-island update|start` interface for the install-once
  `tide-launch` wrapper outside the repository. Explicit wrapper invocation
  requests update and start; failed update prevents startup.
- Optimize redundant queries, sorting and model writes without sacrificing
  image quality, interaction, prewarm, locale, live palette or safety.
  Measure timing/callbacks and memory separately; no unmeasured RAM/FPS claims.
- In default read-only mode, notification previews are ephemeral and icon-only: no visible app
  label, no invented sender/attachment, show bounded native summary/body
  as PlainText only behind verified gates. Keep only current content;
  no history, logs, status IPC or automatic links/actions. Release
  preview on native withdrawal/replacement, unsafe/stale lease, expiry,
  dismissal or explicit page. Reject pre-baseline/replayed helper packets.
  Control Center preview switch uses one persisted bool in shell state;
  Config hard-off wins, no worker while off, never change native DND.
- Default mode never owns the FDO notification name. Explicit independent
  notification mode requires native daemon disabled and bus free; one
  parent-bound Gio receiver, no queue/replacement, sender-scoped actions,
  bounded RAM-only history, lock/DND fail closed. Native config handoff and
  handback remain manual; guard restores bar separately, never implicitly
  change notification mode during update. No polkit agent or Hyprland backend.
  Noctalia core remains functional, including Floating Wallhaven and Accordion.
- Capture privacy dots indicate linked PipeWire graph resources, not process
  presence or proof of media flowing. Allocate width/overview rows only while
  active. Gate ephemeral application.name details on actual hover + freshly
  confirmed native unlock and acknowledged narrow lock/owner subscription;
  clear on leave, ambiguity, graph/owner loss or lock. DND-independent;
  no media contents, titles, duration, history, logs, status IPC or device
  control. Preserve fixed reserve; do not claim direct-V4L2 or all screen
  sharing detection.
- Use installed services and fonts; don't introduce a heavyweight runtime,
  dependency bundle, global configuration or autostart without request.
- Documentation is part of every functionality change, bug fix or
  architecture decision. Update relevant README.md, AGENTS.md,
  VERIFICATION.md and agent skills/context with accurate behavior, usage,
  tests, limitations and current status before commit/push. Every AGENTS.md
  we create repeats this rule. Put explanations and notes in centralized
  Markdown, replace obsolete guidance, and keep code comments minimal:
  retain only non-obvious invariants, safety-critical details and races.
  Preserve pragmas, licenses and source attribution.
- Verify the real relevant behavior in the isolated test environment.
  Distinguish QML offscreen/fixture results from a real KineticWE session.
  No Fedora write/activation unless explicitly requested. Never run real
  power actions in tests.

User-facing trial and rollback: [README.md](README.md).
Measured results and limitations: [VERIFICATION.md](VERIFICATION.md).
