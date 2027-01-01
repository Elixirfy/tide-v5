# Components

See [root AGENTS](../AGENTS.md) and [interaction](../.agents/skills/island-interaction/SKILL.md).
Render under the single IslandShell; no standalone notification window or dynamic reserve.
Notification: icon from trusted resolved DesktopEntry, plain native summary/body, no visible
app label or invented sender. TextMetrics sizes width independently of layout; hide content
immediately on exit. Preserve picker motion and stable input masks. Keyboard targets use stable UUID/app ID;
never activate a shifted model index after asynchronous removal/reorder.
Control Center's Island preview switch binds NotificationPreference only; native DND stays separate.
Keep the row keyboard/focus accessible, localized and within the existing fixed panel geometry.
