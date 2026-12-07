import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import "IntakeState.js" as Intake
import "DecisionPolicy.js" as Decision
import "EndpointPolicy.js" as Endpoint

Item {
    id: root
    property bool active: false
    property string program: "miilo"
    readonly property string settingsPath: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/miilo-one/intake.ini"
    property alias transport: config.transport
    property alias socketFile: config.socketFile
    property alias endpoint: config.endpoint
    property alias tokenFile: config.tokenFile
    property alias unencryptedHttpEndpoint: config.unencryptedHttpEndpoint
    readonly property bool allowUnencryptedHttp: endpoint.trim() !== "" && unencryptedHttpEndpoint === endpoint.trim()
    readonly property bool remoteHttp: (Endpoint.inspect(endpoint) || {}).remoteHttp === true
    readonly property string transportError: transport === "socket" ? "" : Endpoint.problem(endpoint, allowUnencryptedHttp)
    property alias speakArrivals: config.speakArrivals
    property alias handoffConfirmation: config.handoffConfirmation
    readonly property string confirmationMode: Decision.mode(config.handoffConfirmation)
    property var pendingDecision: null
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
        property string unencryptedHttpEndpoint: ""
        property bool speakArrivals: false
        property string handoffConfirmation: "click"
        property string seen: "[]"
    }
    function setAllowUnencryptedHttp(allowed) { unencryptedHttpEndpoint = allowed ? endpoint.trim() : ""; }
    function startRequest() {
        if (transportError) { error = transportError; stale = true; return; }
        process.requestGeneration = connectionGeneration; process.running = true;
    }
    function refresh() {
        if (!configured || busy) return;
        mutating = false; commandArguments = ["list"]; startRequest();
    }
    function feedback(text) { message = text; decisionCompleted(text); }
    function cancelDecision() { pendingDecision = null; }
    function pendingItem() {
        const item = Decision.current(pendingDecision, items, confirmationMode, Date.now());
        return item && Intake.available(item, pendingDecision.action) && Intake.activeItem(item) ? item : null;
    }
    function isPendingDecision(item) { return pendingItem() !== null && Decision.sameItem(pendingDecision.item, item); }
    function requestDecision(item, action, method, workUrl) {
        if (busy || stale) return;
        item = items.find(current => Decision.sameItem(current, item));
        if (!item || !Intake.available(item, action) || !Intake.activeItem(item)) return;
        cancelDecision();
        if (confirmationMode === "direct") { queueDecision(item, action, method, workUrl); return; }
        pendingDecision = { item: JSON.parse(JSON.stringify(item)), action: action, workUrl: workUrl || "", mode: confirmationMode, expiresAt: Date.now() + 60000 };
        confirmationExpiry.restart();
        const task = Intake.details(item).source.externalId;
        feedback(Decision.prompt(action, task, confirmationMode));
    }
    function confirmDecision(method) {
        const item = pendingItem();
        if (busy || stale || !item || (method !== "manual" && !(["voice", "typed"].includes(method) && confirmationMode === "spoken"))) return;
        const action = pendingDecision.action, workUrl = pendingDecision.workUrl;
        cancelDecision();
        queueDecision(item, action, method, workUrl);
    }
    function receiveText(text, method) {
        const confirmation = Decision.reply(text);
        if (confirmation) {
            const item = pendingItem();
            if (!item) { cancelDecision(); feedback("No action is waiting for confirmation."); return true; }
            if (confirmation.decision !== pendingDecision.action) { feedback("That confirmation is for a different action."); return true; }
            if (confirmation.target && !Intake.resolve(pendingDecision.action + " " + confirmation.target, [item]).item) { feedback("That is not the task waiting for confirmation."); return true; }
            if (confirmation.action === "cancel") { cancelDecision(); feedback("Action cancelled."); }
            else if (confirmationMode === "spoken") confirmDecision(method === "voice" ? "voice" : "typed");
            else feedback("Choose Confirm " + Decision.name(pendingDecision.action) + " in Inbox.");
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
        if (["accept", "handoff"].includes(action) || (Intake.advertised(item, action) || {}).confirmation === "explicit") requestDecision(item, action, method || "manual", workUrl);
        else queueDecision(item, action, method, workUrl);
    }
    function queueDecision(item, action, method, workUrl) {
        if (busy || stale) return;
        const now = new Date();
        const id = "native-intake-" + now.getTime() + "-" + (++serial) + "-" + Math.floor(Math.random() * 1000000000);
        try {
            commandArguments = Intake.command(item, action, id, now.toISOString(), new Date(now.getTime() + 4 * 3600000).toISOString(), workUrl);
            commandArguments = commandArguments.concat(["--method", method === "voice" ? "voice" : "manual"]);
            retryArguments = commandArguments.slice(); mutating = true; error = ""; startRequest();
        } catch (_) { error = "Action unavailable. Refresh the inbox."; }
    }
    function retry() {
        if (!busy && retryArguments.length) { commandArguments = retryArguments.slice(); mutating = true; startRequest(); }
    }
    function invalidateConnection() {
        connectionGeneration++; items = []; cursor = ""; stale = true; retryArguments = []; cancelDecision(); message = "";
        process.running = false;
        if (active) Qt.callLater(refresh);
    }
    onTransportChanged: invalidateConnection()
    onSocketFileChanged: invalidateConnection()
    onEndpointChanged: invalidateConnection()
    onTokenFileChanged: invalidateConnection()
    onUnencryptedHttpEndpointChanged: invalidateConnection()
    onActiveChanged: { if (active) refresh(); else cancelDecision(); }
    onHandoffConfirmationChanged: cancelDecision()
    onStaleChanged: if (stale) cancelDecision()
    onItemsChanged: if (pendingDecision && !pendingItem()) cancelDecision()
    Process {
        id: process; objectName: "intakeRequest"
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
    Timer { id: confirmationExpiry; interval: 60000; onTriggered: root.cancelDecision() }
    Timer { id: refreshLater; interval: 20; onTriggered: root.refresh() }
    Timer { interval: 15000; running: root.active && root.configured; repeat: true; onTriggered: root.refresh() }
    Timer { interval: 35000; running: process.running; onTriggered: { process.signal(15); root.stale = true; } }
}
