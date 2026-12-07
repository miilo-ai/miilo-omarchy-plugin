// Connection consent is scoped to one exact configured endpoint, never an IP range.
function inspect(value) {
    if (typeof value !== "string") return null;
    const text = value.trim();
    const match = /^(https?):\/\/(\[[0-9a-f:.]+\]|[a-z0-9.-]+)(?::([0-9]{1,5}))?(\/[^?#\s\\]*)?$/i.exec(text);
    if (!match || /[\x00-\x20\x7f\\]/.test(text) || (match[3] && (+match[3] < 1 || +match[3] > 65535))) return null;
    const host = match[2].toLowerCase();
const parts = host.split(".");
const ipv4 = parts.length === 4 && parts.every(part => /^(0|[1-9][0-9]{0,2})$/.test(part) && +part <= 255);
if (parts.length === 4 && parts.every(part => /^[0-9]+$/.test(part)) && !ipv4) return null;
const loopback = ["localhost", "[::1]"].includes(host) || (ipv4 && parts[0] === "127");
return {remoteHttp: match[1].toLowerCase() === "http" && !loopback};
}
function problem(value, allowUnencrypted) {
    const endpoint = inspect(value);
    if (!endpoint) return "Use an HTTP(S) endpoint without inline credentials, a query or a fragment.";
    return endpoint.remoteHttp && !allowUnencrypted ? "This endpoint uses unencrypted HTTP. Enable Allow unencrypted HTTP for this development connection, or use HTTPS." : "";
}
