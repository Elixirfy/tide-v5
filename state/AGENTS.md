# State

See [architecture](../.agents/skills/island-architecture/SKILL.md). IslandState owns base mode,
pointer/pin, OSD/notification priority and TTL. Keep one ephemeral preview, never a content queue;
clear app/title/body/icon on close, unsafe, dismissal, explicit page or expiry. No new base
notification mode or content IPC. Workspace keys and successful Control Center preview toggle keyboard activity defer idle dismissal
without making either panel permanently pinned; Esc during destination reveal still cancels.
