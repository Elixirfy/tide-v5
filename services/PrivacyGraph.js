.pragma library

const maxNodes = 512
const maxGroups = 512
const maxTracked = 128
const maxApps = 3
const kinds = ["mic", "camera", "screen"]

function technicalScreenName(value) {
    if (typeof value !== "string" || value.length > 512) return false
    const name = value.toLowerCase()
    return ["kwin-screencast-", "xdpw-stream", "xdph-streaming", "gsr-default",
        "game capture", "screen", "desktop", "display", "cast", "webrtc"]
        .some(prefix => name.startsWith(prefix))
        || ["screen-cast", "screen-capture", "desktop-capture", "monitor-capture",
            "window-capture", "game-capture"].some(fragment => name.includes(fragment))
}

function prepare(ready, nodes, groups, types) {
    const unavailable = { valid: false, tracked: [], microphones: [], video: [] }
    if (!ready || !nodes || !groups || nodes.length > maxNodes || groups.length > maxGroups)
        return unavailable
    const present = new Set(nodes), tracked = new Set(), microphones = new Set(), video = []
    for (const group of groups) {
        const from = group?.source, to = group?.target
        if (!from || !to || !present.has(from) || !present.has(to)) continue
        for (const node of [from, to]) {
            if (node.type === types.audioInput) {
                tracked.add(node)
                microphones.add(node)
            }
        }
        if ((from.type === types.videoSource || (from.type === types.untracked && technicalScreenName(from.name)))
            && (to.type === types.untracked || to.type === types.videoSink)) {
            tracked.add(from); tracked.add(to)
            video.push({ source: from, target: to })
        }
        if (tracked.size > maxTracked) return unavailable
    }
    return { valid: true, tracked: Array.from(tracked), microphones: Array.from(microphones), video }
}

function truthy(value) {
    return value === "true" || value === "1" || value === true || value === 1
}

function applicationName(props) {
    const value = props?.["application.name"]
    if (typeof value !== "string" || value.length > 256
        || /[\x00-\x1f\x7f-\x9f\u200e\u200f\u202a-\u202e\u2066-\u2069]/.test(value))
        return ""
    const text = Array.from(value.trim().replace(/\s+/g, " "))
    return text.length <= 40 ? text.join("") : text.slice(0, 39).join("") + "…"
}

function describe(prepared, details) {
    if (!prepared?.valid) return []
    const active = new Map()
    function add(kind, props) {
        const label = details ? applicationName(props) : ""
        let record = active.get(kind)
        if (!record) {
            record = { kind, apps: [], more: false }
            active.set(kind, record)
        }
        if (details && label && !record.apps.includes(label)) {
            if (record.apps.length < maxApps) record.apps.push(label)
            else record.more = true
        }
    }
    for (const node of prepared.microphones) {
        if (!node?.ready) continue
        const props = node.properties
        if (props?.["media.class"] === "Stream/Input/Audio" && !props["node.link-group"]
            && !truthy(props["node.passive"]) && !truthy(props["stream.capture.sink"])) add("mic", props)
    }
    for (const pair of prepared.video) {
        if (!pair.source?.ready || !pair.target?.ready) continue
        const source = pair.source.properties, consumer = pair.target.properties
        const mediaClass = source?.["media.class"]
        if (consumer?.["media.class"] !== "Stream/Input/Video" || typeof mediaClass !== "string"
            || !mediaClass.includes("Video") || mediaClass.includes("Audio")) continue
        if (technicalScreenName(pair.source.name)) add("screen", consumer)
        else if (mediaClass === "Video/Source") add("camera", consumer)
    }
    return kinds.map(kind => active.get(kind)).filter(record => record !== undefined)
}
