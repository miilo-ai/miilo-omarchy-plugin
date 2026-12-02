import QtQuick
import Quickshell
import Quickshell.Io

// Optional local adapter: readiness only, never credential contents.
Item {
    id: root
    property string helper: Quickshell.env("MIILO_ACCESS_HELPER") || ""
    property bool active: true
    property string state: helper ? "checking" : "unsupported"
    property bool unlocking: false
    readonly property bool busy: probe.running || unlock.running
    readonly property bool canUnlock: helper.startsWith("/") && state === "locked" && !busy
    signal recovered()
    function accept(text, code) {
        let next = "unavailable";
        try {
            if (code !== 0 || text.length > 4096) throw Error();
            const reply = JSON.parse(text);
            if (reply.schemaVersion !== 1 || !["ready", "locked", "unavailable"].includes(reply.state)) throw Error();
            next = reply.state;
        } catch (_) {}
        const changed = state !== next;
        state = next;
        if (next === "ready" && changed) recovered();
    }
    function refresh() {
        if (!active || busy) return;
        if (!helper.startsWith("/")) { state = helper ? "unavailable" : "unsupported"; return; }
        probe.running = true;
    }
    function requestUnlock() {
        if (!canUnlock || !active) return;
        unlocking = true;
        unlock.running = true;
    }
    onActiveChanged: if (active) refresh()
    onHelperChanged: { state = helper ? "checking" : "unsupported"; refresh(); }
    Component.onCompleted: refresh()
    Process {
        id: probe; command: [root.helper, "status"]
        stdout: StdioCollector { id: statusReply }
        onExited: code => root.accept(statusReply.text, code)
    }
    Process {
        id: unlock; command: [root.helper, "unlock"]
        // Ignore all adapter output; status is rechecked independently.
        onExited: { root.unlocking = false; recheck.restart(); }
    }
    Timer { id: recheck; interval: 0; onTriggered: root.refresh() }
    Timer { interval: 15000; repeat: true; running: root.active && !!root.helper; onTriggered: root.refresh() }
    Timer { interval: 6000; running: probe.running; onTriggered: { probe.signal(15); root.state = "unavailable"; } }
    Timer { interval: 300000; running: unlock.running; onTriggered: unlock.signal(15) }
}
