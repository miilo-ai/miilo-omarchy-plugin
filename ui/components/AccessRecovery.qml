import QtQuick
import Quickshell
import Quickshell.Io

// Optional local adapter: readiness only, never credential contents.
Item {
    id: root
    property string environmentHelper: Quickshell.env("MIILO_ACCESS_HELPER") || ""
    property string configuredHelper: ""
    property bool configurationError: false
    property string configurationPath: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/miilo/access.json"
    property string helper: environmentHelper || configuredHelper
    property bool active: true
    property string state: helper ? "checking" : "unsupported"
    property bool unlocking: false
    readonly property bool busy: probe.running || unlock.running
    readonly property bool canUnlock: helper.startsWith("/") && state === "locked" && !busy
    signal recovered()
    function configure(text) {
        try {
            if(text.length>4096)throw Error();
            const value=JSON.parse(text);
            if(value.schemaVersion!==1 || typeof value.helper!=="string" || !value.helper.startsWith("/"))throw Error();
            configuredHelper=value.helper;configurationError=false;
        }catch(_){configuredHelper="";configurationError=true;}
        if(!environmentHelper){state=configurationError?"unavailable":helper?"checking":"unsupported";refresh();}
    }
    FileView {
        path: root.configurationPath; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: root.configure(text())
        onLoadFailed: error => {
            if(!root.environmentHelper && root.helper===root.configuredHelper){
                root.configuredHelper="";root.configurationError=error!==FileViewError.FileNotFound;
                root.state=root.configurationError?"unavailable":"unsupported";
            }
        }
    }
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
        if (!helper.startsWith("/")) { state = helper || configurationError ? "unavailable" : "unsupported"; return; }
        probe.requestedHelper=helper;probe.running = true;
    }
    function requestUnlock() {
        if (!canUnlock || !active) return;
        unlocking = true;
        unlock.running = true;
    }
    onActiveChanged: if (active) refresh()
    onHelperChanged: { state = helper ? "checking" : configurationError ? "unavailable" : "unsupported"; refresh(); }
    Component.onCompleted: refresh()
    Process {
        id: probe; property string requestedHelper: ""; command: [requestedHelper, "status"]
        stdout: StdioCollector { id: statusReply }
        onRunningChanged: if(!running && root.state==="checking")root.state="unavailable"
        onExited: code => {if(requestedHelper===root.helper&&!root.configurationError)root.accept(statusReply.text, code);else recheck.restart();}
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
