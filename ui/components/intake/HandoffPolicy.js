// Local interaction policy only. Provider capabilities and CLI authorization still apply.
function mode(value) { return ["click", "spoken", "direct"].includes(value) ? value : "click"; }
function identity(item) {
    var intake = item && item.extensions && item.extensions["io.miilo.intake"];
    var source = intake && intake.source;
    return item && source ? JSON.stringify([item.providerId, item.id, item.revision,
        intake.workflowId, source.connectionId, source.externalId, source.revision]) : "";
}
function sameItem(first, second) { var key = identity(first); return key !== "" && key === identity(second); }
function current(pending, items, selectedMode, now) {
    if (!pending || pending.mode !== mode(selectedMode) || !Number.isFinite(pending.expiresAt) || pending.expiresAt <= now) return null;
    return (items || []).find(function(item) { return sameItem(pending.item, item); }) || null;
}
function reply(text) {
    if (typeof text !== "string" || text.length > 4000 || /[\r\n\x00]/.test(text)) return null;
    var match = /^(?:please\s+)?(confirm|cancel)\s+handoff(?:\s+(.+?))?[.!]?$/i.exec(text.trim());
    return match ? { action: match[1].toLowerCase(), target: (match[2] || "").replace(/[.!]$/, "").trim() } : null;
}
