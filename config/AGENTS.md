# Configuration

See [architecture](../.agents/skills/island-architecture/SKILL.md). Follow session locale and live
Noctalia palette. Geometry tokens constrain single stable window; notification height 78, width
bounded by intrinsic content and max 560. Never change reserve by page or notification.
NotificationPreference stores only the explicit bool in per-shell XDG state via bounded atomic nofollow helper;
Config.enableNotificationIsland false is a hard off, malformed/unreadable state fails closed.

Typography follows the platform default Qt Text font for both body and display. Do not hardcode a user-specific family; keep existing size/weight and vector icons, and test system font changes without bundling installed font files.
