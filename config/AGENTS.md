# Configuration

See [architecture](../.agents/skills/island-architecture/SKILL.md). Follow session locale and live
Noctalia palette. Geometry tokens constrain single stable window; notification height 78, width
bounded by intrinsic content and max 560. Never change reserve by page or notification.
Config.windowGap defaults to 2 logical px, separate from KineticWE's tiling gaps;
clamp negative values to zero to avoid reserving less than the collapsed pill.
NotificationPreference stores only the explicit bool in per-shell XDG state via bounded atomic nofollow helper;
Config.enableNotificationIsland false is a hard off, malformed/unreadable state fails closed.

Typography follows the platform default Qt Text font for both body and display. Do not hardcode a user-specific family; use Theme.smallSize/labelSize/bodySize for readable meaningful text (12/13/14 logical px), the shared idleClockSize/Weight/LetterSpacing (15 logical px, DemiBold, 0.35px) for idle clock and notification preview, and vector icons. Test system font changes without bundling installed font files.

Capture privacy kinds use distinct green microphone, red camera and amber
screen dots with contrast against the live surface and localized text/icon
meaning in overview. Dot width is conditional; reserve stays fixed.

## Documentation contract

For every functionality change, bug fix or architecture decision, update
relevant README.md, AGENTS.md, VERIFICATION.md and agent skills/context
with accurate behavior, usage, tests, limitations and current status before
commit/push. Every AGENTS.md we create repeats this rule. Put explanations
and notes in centralized Markdown; keep code comments minimal, preserving
safety-critical comments and non-obvious invariants. See [documentation discipline](../.agents/skills/documentation-discipline/SKILL.md).
