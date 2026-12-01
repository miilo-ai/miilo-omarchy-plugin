// Pure presentation helpers; backend authorization remains authoritative.
function details(item) {
    var value = item && item.extensions && item.extensions["io.miilo.intake"];
    function identity(v) { return typeof v === "string" && v.trim().length > 0 && v.length <= 512; }
    if (!value || value.version !== 1 || !value.source ||
        !identity(value.source.connectionId) || !identity(value.source.externalId) || !identity(value.source.revision) || !identity(value.workflowId) ||
        !["pending","accepted","deferred","dismissed"].includes(value.decision) ||
        !["not_started","queued","running","checking","ready_for_review","completed","blocked","cancelled"].includes(value.execution) ||
        !["not_required","pending","synchronized","failed"].includes(value.synchronization)) return null;
    return value;
}
function available(item, action) {
    if (!details(item) || item.health !== "healthy" || typeof item.revision !== "string" || !item.revision) return false;
    return (item.actions || []).some(function(a) { if (a.id !== "intake." + action || a.available !== true || !["read","bounded"].includes(a.risk) || !["none","explicit"].includes(a.confirmation)) return false;
        var required = a.inputSchema && a.inputSchema.required || [];
        return Array.isArray(required) && required.every(function(key) { return action === "defer" && key === "until"; }); });
}
function command(item, action, requestId, confirmedAt, until, workUrl) {
    if (!available(item, action)) throw new Error("Action unavailable; refresh the inbox");
    var args = ["decide", item.providerId + "/" + item.id, "--action", action,
        "--revision", item.revision, "--request-id", requestId, "--confirmed-at", confirmedAt];
    if (action === "defer") args.push("--until", until);
    if (workUrl) {
        if (action !== "handle" || !safeLink(workUrl)) throw new Error("Invalid work reference");
        args.push("--work-url", workUrl);
    }
    return args;
}
function label(item) {
    var value = details(item);
    if (!value) return "Unsupported intake details";
    if (item.health === "stale") return "Unavailable";
    if (value.synchronization === "failed") return "Source update failed";
    if (value.synchronization === "pending") return "Updating source";
    var work = workContext(item);
    if (work && work.owner === "manual") return "You’re handling this";
    if (value.decision === "accepted") return String(value.execution).replace(/_/g, " ");
    return value.decision === "pending" ? "Needs you" : value.decision;
}

// Conservative local intent resolution. No model can grant a new capability.
function resolve(text, items) {
    if (typeof text !== "string" || text.length > 4000) return {handled:false};
    var normalized = text.trim().replace(/^(?:I am|I’m|I'm) handling(?: this)?/i, "handle").replace(/^hand (.+) to factory[.!]?$/i, "handoff $1");
    var match = /^(?:please\s+)?(accept|defer|dismiss|later|handle|release|handoff)(?:\s+(.+?))?[.!]?$/i.exec(normalized);
    if (!match) return {handled:false};
    var action = /^(later|defer)$/i.test(match[1]) ? "defer" : match[1].toLowerCase();
    var target = (match[2] || "").replace(/[.!]$/, "").trim().toLowerCase();
    var candidates = items.filter(function(item) {
        if (!available(item, action)) return false;
        var source = details(item).source || {};
        return !target || target === "it" || target === "that" ||
            String(item.id).toLowerCase() === target || String(source.externalId || "").toLowerCase() === target ||
            (String(details(item).workflowId) + "/" + String(source.externalId)).toLowerCase() === target ||
            (String(source.connectionId) + "/" + String(source.externalId)).toLowerCase() === target ||
            String(item.title).toLowerCase() === target;
    });
    return candidates.length === 1 ? {handled:true,item:candidates[0],action:action} :
        {handled:true,message:candidates.length ? "Which task? Say its identifier or title." : "No available task matches that decision."};
}

function safeLink(url) { return typeof url === "string" && url.length <= 2048 && /^https:\/\/[^/@?#\s\\]+\//i.test(url) && !/[\s\x00-\x1f\\]/.test(url); }
function reference(item) {
    var value = details(item);
    return value && value.source ? String(value.workflowId) + " / " + String(value.source.externalId) : "";
}

function workContext(item) {
    var value = item && item.extensions && item.extensions["io.miilo.intake.work"];
    // A Repeater exposes nested JSON arrays as Qt sequences. Normalize only
    // this bounded metadata before applying the same strict JSON validation.
    try { value = JSON.parse(JSON.stringify(value)); } catch (_) { return null; }
    if (!value || value.version !== 1 || !["unclaimed","manual","factory"].includes(value.owner) ||
        !["unknown","not_started","in_progress","done"].includes(value.sourceCategory) ||
        !["available","unavailable","not_supported"].includes(value.linksStatus) ||
        !(value.sourceStatus === null || typeof value.sourceStatus === "string" && value.sourceStatus.length <= 512) ||
        !Array.isArray(value.links) || value.links.length > 32 || value.links.some(function(link) { return !safeLink(link.url) || !["branch","pull_request"].includes(link.kind) || !["source_link","owner_confirmed"].includes(link.provenance); })) return null;
    return value;
}
function advertised(item, action) { return (item.actions || []).find(function(a) { return a.id === "intake." + action; }); }
function acceptReason(item) {
    var accept = advertised(item, "accept");
    return accept && !accept.available ? accept.unavailableReason || "Accept is unavailable" : "";
}

// The Inbox is an active queue, not the backing store's retained history.
// Use normalized contract states, never provider-specific status text.
function activeItem(item) {
    var value = details(item);
    if (["complete", "completed", "cancelled"].includes(item.lifecycle)) return false;
    if (value && (["completed", "cancelled"].includes(value.execution) ||
                  ["dismissed", "deferred"].includes(value.decision))) return false;
    var work = workContext(item);
    if (work && work.sourceCategory === "done") return false;
    // Lost source membership must not look like a new actionable ticket.
    // Keep dispatched work visible even while its source is unreachable.
    return !(item.health === "stale" && value && value.execution === "not_started");
}
function activeItems(items) { return (items || []).filter(activeItem); }
