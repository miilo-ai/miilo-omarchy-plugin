import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import "IntakeState.js" as Intake
import "HandoffPolicy.js" as Handoff

Item {
    id: root
    property bool active: false
    property string program: "miilo"
    readonly property string settingsPath: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/miilo-one/intake.ini"
    property alias transport: config.transport
    property alias socketFile: config.socketFile
    property alias endpoint: config.endpoint
    property alias tokenFile: config.tokenFile
    property alias speakArrivals: config.speakArrivals
    property alias handoffConfirmation: config.handoffConfirmation
    readonly property string handoffMode: Handoff.mode(config.handoffConfirmation)
    property var pendingHandoff: null
    signal decisionCompleted(string message)
    signal tasksArrived(int count)
    property var items: []
    property string cursor: ""
    property string error: ""
    property string message: ""
    property bool stale: true
    property int serial: 0
    property int connectionGeneration: 0
    property var commandArguments: ["list"]
    property bool mutating: false
    property var retryArguments: []
    readonly property bool configured: transport === "socket" ? socketFile.trim() !== "" : endpoint.trim() !== "" && tokenFile.trim() !== ""
    readonly property bool busy: process.running
    Settings {
        id: config
        category: "Intake"
        location: "file://" + root.settingsPath.split("/").map(encodeURIComponent).join("/")
        property string transport: "socket"
        property string socketFile: ""
        property string endpoint: ""
        property string tokenFile: ""
        property bool speakArrivals: false
        property string handoffConfirmation: "click"
        property string seen: "[]"
    }
    function refresh() {
        if (!configured || busy) return;
        mutating = false; commandArguments = ["list"]; process.requestGeneration = connectionGeneration; process.running = true;
    }
    function feedback(text) { message = text; decisionCompleted(text); }
    function cancelHandoff() { pendingHandoff = null; }
    function pendingItem() {
        const item = Handoff.current(pendingHandoff, items, handoffMode, Date.now());
        return item && Intake.available(item, "handoff") && Intake.activeItem(item) ? item : null;
    }
    function isPendingHandoff(item) { return pendingItem() !== null && Handoff.sameItem(pendingHandoff.item, item); }
    function requestHandoff(item, method) {
        if (busy || stale) return;
        item = items.find(current => Handoff.sameItem(current, item));
        if (!item || !Intake.available(item, "handoff") || !Intake.activeItem(item)) return;
        cancelHandoff();
        if (handoffMode === "direct") { queueDecision(item, "handoff", method); return; }
        pendingHandoff = { item: JSON.parse(JSON.stringify(item)), mode: handoffMode, expiresAt: Date.now() + 60000 };
        confirmationExpiry.restart();
        const task = Intake.details(item).source.externalId;
        feedback(handoffMode === "spoken" ? "Hand " + task + " to Factory? Say confirm handoff " + task + ", or cancel handoff." : "Review " + task + " in Inbox and choose Confirm handoff.");
    }
    function confirmHandoff(method) {
        const item = pendingItem();
        if (busy || stale || !item || (method !== "manual" && !(["voice", "typed"].includes(method) && handoffMode === "spoken"))) return;
        cancelHandoff();
        queueDecision(item, "handoff", method);
    }
    function receiveText(text, method) {
        const confirmation = Handoff.reply(text);
        if (confirmation) {
            const item = pendingItem();
            if (!item) { cancelHandoff(); feedback("No handoff is waiting for confirmation."); return true; }
            if (confirmation.target && !Intake.resolve("handoff " + confirmation.target, [item]).item) { feedback("That is not the task waiting for confirmation."); return true; }
            if (confirmation.action === "cancel") { cancelHandoff(); feedback("Handoff cancelled."); }
            else if (handoffMode === "spoken") confirmHandoff(method === "voice" ? "voice" : "typed");
            else feedback("Choose Confirm handoff in Inbox.");
            return true;
        }
        const value = Intake.resolve(text, items);
        if (!value.handled) return false;
        if (busy || stale) { message = "Refresh the inbox before deciding."; return true; }
        if (value.item) decide(value.item, value.action, method);
        else { message = value.message; decisionCompleted(message); }
        return true;
    }
    function announce(items) {
        let seen;
        try { seen = JSON.parse(config.seen); if (!Array.isArray(seen)) seen = []; } catch (_) { seen = []; }
        let count = 0;
        for (const item of items) {
            const details = Intake.details(item);
            if (!details || details.decision !== "pending" || (Intake.workContext(item) || {}).owner === "manual") continue;
            const key = JSON.stringify([root.transport,root.socketFile,root.endpoint,item.providerId,item.id,item.revision]);
            if (!seen.includes(key)) { seen.push(key); count++; }
        }
        config.seen = JSON.stringify(seen.slice(-256));
        if (count) tasksArrived(count);
    }
    function decide(item, action, method, workUrl) {
        if (action === "handoff") requestHandoff(item, method || "manual");
        else queueDecision(item, action, method, workUrl);
    }
    function queueDecision(item, action, method, workUrl) {
        if (busy || stale) return;
        const now = new Date();
        const id = "native-intake-" + now.getTime() + "-" + (++serial) + "-" + Math.floor(Math.random() * 1000000000);
        try {
            commandArguments = Intake.command(item, action, id, now.toISOString(), new Date(now.getTime() + 4 * 3600000).toISOString(), workUrl);
            commandArguments = commandArguments.concat(["--method", method === "voice" ? "voice" : "manual"]);
            retryArguments = commandArguments.slice(); mutating = true; error = ""; process.requestGeneration = connectionGeneration; process.running = true;
        } catch (_) { error = "Action unavailable. Refresh the inbox."; }
    }
    function retry() {
        if (!busy && retryArguments.length) { commandArguments = retryArguments.slice(); mutating = true; process.requestGeneration = connectionGeneration; process.running = true; }
    }
    function invalidateConnection() {
        connectionGeneration++; items = []; cursor = ""; stale = true; retryArguments = []; cancelHandoff(); message = "";
        process.running = false;
        if (active) Qt.callLater(refresh);
    }
    onTransportChanged: invalidateConnection()
    onSocketFileChanged: invalidateConnection()
    onEndpointChanged: invalidateConnection()
    onTokenFileChanged: invalidateConnection()
    onActiveChanged: { if (active) refresh(); else cancelHandoff(); }
    onHandoffConfirmationChanged: cancelHandoff()
    onStaleChanged: if (stale) cancelHandoff()
    onItemsChanged: if (pendingHandoff && !pendingItem()) cancelHandoff()
    Process {
        id: process
        property int requestGeneration: -1
        command: ["env", "PATH=" + Quickshell.env("HOME") + "/.local/bin:" + Quickshell.env("PATH"), root.program, "--json"].concat(root.transport === "socket" ? ["--socket", root.socketFile] : ["--endpoint", root.endpoint, "--token-file", root.tokenFile]).concat(["inbox"]).concat(root.commandArguments)
        stdout: StdioCollector { id: reply }
        onExited: code => {
            if (requestGeneration !== root.connectionGeneration) return;
            try {
                if (code !== 0 || reply.text.length > 2097152) throw Error();
                const value = JSON.parse(reply.text);
                if (root.mutating) {
                    if (!["accepted", "completed"].includes(value.status)) throw Error();
                    root.message = value.message || "Decision recorded.";
                    root.decisionCompleted(root.message);
                    root.retryArguments = []; root.stale = true; refreshLater.start();
                } else {
                    if (!Array.isArray(value.items)) throw Error();
                    if (root.cursor !== value.cursor || root.stale) { root.announce(value.items); root.items = value.items; root.cursor = value.cursor; } root.stale = false;
                }
                root.error = "";
            } catch (_) {
                root.stale = true;
                root.error = root.mutating ? "Outcome unknown. Refresh or retry the same request." : "Intake unavailable. Check the connection.";
            }
        }
    }
    Timer { id: confirmationExpiry; interval: 60000; onTriggered: root.cancelHandoff() }
    Timer { id: refreshLater; interval: 20; onTriggered: root.refresh() }
    Timer { interval: 15000; running: root.active && root.configured; repeat: true; onTriggered: root.refresh() }
    Timer { interval: 35000; running: process.running; onTriggered: { process.signal(15); root.stale = true; } }
}
