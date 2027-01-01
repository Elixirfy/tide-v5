# Services

See [root AGENTS](../AGENTS.md) and [backend contracts](../.agents/skills/island-backends/SKILL.md).
Use verified fixed local APIs, explicit actions and conservative capability checks. Notification
worker only reads fresh active snapshots after lock/DND/filter/owner gate; no history, monitoring,
raw icon hints, content logs or status. Keep one preview, re-sample after the fresh arrival gate, fence helper generation/sequence
and validate close/change and lease;
synthetic fixtures only.
User preference gate uses NotificationPreference; disable stops worker and clears the lease,
re-enable takes a new generation/baseline, never native DND.
