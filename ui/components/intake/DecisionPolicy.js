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
function name(action) { return ({accept:"acceptance",handoff:"handoff",defer:"deferral",dismiss:"dismissal",handle:"ownership",release:"release"})[action] || "action"; }
function prompt(action, task, mode) {
    const label = name(action);
    if (mode !== "spoken") return "Review " + task + " in Inbox and choose Confirm " + label + ".";
    const question = action === "handoff" ? "Hand " + task + " to Factory?" : "Confirm " + label + " of " + task + "?";
    return question + " Say confirm " + label + " " + task + ", or cancel " + label + ".";
}
function reply(text) {
    if (typeof text !== "string" || text.length > 4000 || /[\r\n\x00]/.test(text)) return null;
    const match = /^(?:please\s+)?(confirm|cancel)\s+(handoff|acceptance|accept|deferral|dismissal|ownership|release)(?:\s+(.+?))?[.!]?$/i.exec(text.trim());
    if (!match) return null;
    const decision = ({acceptance:"accept",accept:"accept",handoff:"handoff",deferral:"defer",dismissal:"dismiss",ownership:"handle",release:"release"})[match[2].toLowerCase()];
    return {action:match[1].toLowerCase(),decision:decision,target:(match[3] || "").replace(/[.!]$/, "").trim()};
}
