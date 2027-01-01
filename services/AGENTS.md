# Services

See [root AGENTS](../AGENTS.md) and [backend contracts](../.agents/skills/island-backends/SKILL.md).
Use verified fixed local APIs, explicit actions and conservative capability checks. Notification
worker only reads fresh active snapshots after lock/DND/filter/owner gate; no history, monitoring,
raw icon hints, content logs or status. Keep one preview, re-sample after the fresh arrival gate, fence helper generation/sequence
and validate close/change and lease;
synthetic fixtures only.
User preference gate uses NotificationPreference; disable stops worker and clears the lease,
re-enable takes a new generation/baseline, never native DND.

Independent notification mode is opt-in and separate from native read-only
preview. `independent_notification_server.py` owns the FDO name only after
the native daemon is explicitly disabled and NameHasOwner confirms free;
RequestName flags=4 (do-not-queue, no replacement), never retries. It is an
exact parent-bound child of guarded Tide, exits on stdin/owner loss; the
controller verifies the manually requested handoff and bar recovery; native
daemon re-enable is an explicit user action only after receiver/name release. Do not invoke native config writes
from this service. No native daemon preview worker in independent mode.
Bound active 64/history 30, only in RAM, no raw image loading, no notification
content logs; use directed sender-scoped D-Bus action/close signals and
revision fences. Lock unavailable is unsafe; independent DND does not modify
Noctalia DND. See backend skill for protocol/guard boundaries.

HistoryChanged is a content-free coalesced mutation pulse, not pushed
history. Fetch snapshots only while view open and safe; cancel on hide.
All independent packets/commands are fenced by DND epoch; local enable
and disable both suppress until exactly matching status acknowledgment.

A disconnected notification sender must not immediately terminate an accepted non-sensitive preview: retain original finite expiry (permanent detached records expire after 6 seconds), invalidate actions and old revisions, reject sender replacement/close or action routing, and refresh open history without replay or a close packet. Sensitive records remain redacted and are discarded on disconnect.

Independent notification diagnostics are aggregate monotonic counters in memory, scoped to the current receiver/QML generation only: accepted/rejected Notify, eligible/enqueued preview, QML received/shown. Existing guarded status exposes only these scalar counts, never app/sender names, ids, text, timestamps, per-app attribution, logs or persistence. Invalid/regressing optional count packets cannot change display gates. Differences identify suppressed or dropped offers without recording notification content.

WallpaperService uses the native effective directory or XDG Pictures default
only when all native directory settings are empty. The async scanner is
bounded, nonrecursive, no shell eval or symlink/parent-directory inference;
revalidate native authority and selected path before apply.
For GTK portal notifications, one canonical image-data variant of exact (iiibiiay) shape and positive coherent width/height/rowstride, 8-bit channels=3/4 matching alpha and exact raw size (final padding optional) may be ignored under an 8 MiB total wire payload cap. Preserve the existing 1 MiB non-image serialized bound and cap oversized hint dictionary/keys; duplicate canonical key, wrong variant type, other oversized data and total overflow refuse. Inspect byte-array serialized size only, never unpack raw image bytes, and never display supplied image; normal sanitization/lock/DND/sender policy unchanged.

Wallpaper catalog order is path-based, never current-first. Revalidate bounded
previous paths only in the previously confirmed same effective directory; a
current change must not reorder same-folder thumbnails or change the capped
catalog. External current is a separate tail; real removal/source changes
reconcile normally.

PrivacyService tracks bounded relevant nodes/link groups through the existing
Quickshell PipeWire singleton. An eligible linked Stream/Input/Audio node
(excluding loopback/passive/capture sink) is microphone; linked video consumer
with technical screen-source marker is screen sharing, otherwise Video/Source
is camera. Link existence, not playback/link-group state, matches native
capture semantics. Direct V4L2 and custom native regex filters are not mirrored.
Read application.name only for ephemeral hovered, freshly verified unlocked
view; sanitize, bound and deduplicate names, never use title/media fields.
PrivacyHoverGate registers only ScreenSaver ActiveChanged and NameOwnerChanged,
waits for busctl's successful monitor acknowledgement before querying native
owner/lock, clears names on event/owner/monitor/graph loss and hover exit;
epoch fences delayed replies. No steady polling, native settings or DND gate.

## Documentation contract

For every functionality change, bug fix or architecture decision, update
relevant README.md, AGENTS.md, VERIFICATION.md and agent skills/context
with accurate behavior, usage, tests, limitations and current status before
commit/push. Every AGENTS.md we create repeats this rule. Put explanations
and notes in centralized Markdown; keep code comments minimal, preserving
safety-critical comments and non-obvious invariants. See [documentation discipline](../.agents/skills/documentation-discipline/SKILL.md).
