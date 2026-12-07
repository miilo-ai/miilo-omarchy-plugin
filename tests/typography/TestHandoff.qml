import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtTest
import Quickshell
import "../../ui/components" as Miilo
import "../../ui/components/intake" as Intake
import "../../vendor/owl" as Owl
Item {
    id: fixture
    width: 650; height: 900
    property string initialMode: ""
    Component.onCompleted: initialMode = actualController.handoffConfirmation
    Owl.MiiloTypography { id: typography }
    QtObject { id: palette; function ink(name) { return name === "accent" ? "#7aa2f7" : name === "background" ? "#18202c" : "#b9d9ff" } }
    Miilo.InteractionTheme { id: fixtureTheme; widget: palette; typography: typography }
    QtObject { id: settingsContext; property var theme: fixtureTheme; property var widget: palette; property bool leftHanded: false }
    Rectangle { anchors.fill: parent; color: fixtureTheme.surface }
    Intake.InboxController { id: actualController; active: false; program: "/bin/echo" }
    QtObject { id: voiceSession; property bool armed: true; property bool muted: false }
    Intake.DecisionSessionGuard { controller: actualController; session: voiceSession }
    Intake.InboxSettings { id: settings; width: parent.width; context: settingsContext; controller: actualController }
    TestCase {
        name: "MiiloHandoff"
        when: true
        onCompletedChanged: if (completed) console.log(qtest_results.failCount === 0 ? "MIILO_HANDOFF_OK" : "MIILO_HANDOFF_FAILED")
        function task() { return {providerId:"custom",id:"task",title:"Synthetic task",revision:"r1",health:"healthy",extensions:{"io.miilo.intake":{version:1,source:{connectionId:"source",externalId:"TASK-1",revision:"source-r1"},workflowId:"project",synchronization:"not_required",decision:"pending",execution:"not_started"}},actions:[{id:"intake.handoff",available:true,risk:"bounded",confirmation:"explicit"}]}; }
        function init() {
            actualController.invalidateConnection();
            voiceSession.armed = true; voiceSession.muted = false;
            actualController.transport = "socket";actualController.socketFile = "/synthetic/intake.sock";
            actualController.handoffConfirmation = "click";
            actualController.items = [task()]; actualController.stale = false;
        }
        function cleanup() { console.log("HANDOFF_CASE", qtest_results.functionName, qtest_results.failed ? "FAILED" : "passed"); actualController.invalidateConnection(); wait(20); }
        function test_a_default_and_persistence() {
            compare(fixture.initialMode, Quickshell.env("MIILO_INTAKE_PERSIST_CHECK") === "1" ? "spoken" : "click");
            actualController.handoffConfirmation = "invalid"; compare(actualController.confirmationMode, "click");
        }
        function test_click_blocks_transcript_dispatch_but_allows_button_confirmation() {
            const before = actualController.serial;
            verify(actualController.receiveText("handoff TASK-1", "voice"));
            verify(actualController.isPendingDecision(actualController.items[0])); compare(actualController.serial, before);
            verify(actualController.receiveText("confirm handoff TASK-1", "voice")); compare(actualController.serial, before);
            verify(actualController.receiveText("confirm handoff TASK-1", "manual")); compare(actualController.serial, before);
            actualController.confirmDecision("voice"); compare(actualController.serial, before);
            actualController.confirmDecision("manual"); compare(actualController.serial, before + 1);
            compare(actualController.pendingDecision, null);
            compare(actualController.commandArguments[actualController.commandArguments.length - 1], "manual");
        }
function test_accept_obeys_the_selected_confirmation_mode(){
    for(const mode of ["click","spoken","direct"]){
        actualController.invalidateConnection();actualController.handoffConfirmation=mode;
        const item=task();item.actions=[{id:"intake.accept",available:true,risk:"bounded",confirmation:"explicit"}];
        actualController.items=[item];actualController.stale=false;
        const before=actualController.serial;
        verify(actualController.receiveText("accept TASK-1","voice"));
        if(mode==="direct")compare(actualController.serial,before+1);
        else {
            compare(actualController.serial,before);
            verify(actualController.pendingDecision!==null);
            actualController.receiveText("confirm acceptance TASK-1","voice");
            compare(actualController.serial,before+(mode==="spoken"?1:0));
            if(mode==="click")actualController.confirmDecision("manual");
            compare(actualController.serial,before+1);
        }
        tryCompare(actualController,"busy",false);
    }
}
function test_confirmation_cannot_confirm_a_different_action(){
    actualController.handoffConfirmation="spoken";
    const item=task();item.actions.push({id:"intake.accept",available:true,risk:"bounded",confirmation:"explicit"});
    actualController.items=[item];const before=actualController.serial;
    actualController.receiveText("accept TASK-1","voice");
    actualController.receiveText("confirm handoff TASK-1","voice");
    compare(actualController.serial,before);compare(actualController.pendingDecision.action,"accept");
    actualController.receiveText("confirm acceptance WRONG","voice");compare(actualController.serial,before);
    actualController.receiveText("cancel acceptance","voice");compare(actualController.pendingDecision,null);
}
        function test_spoken_requires_separate_turn_and_preserves_method() {
            actualController.handoffConfirmation = "spoken";
            const before = actualController.serial;
            actualController.receiveText("handoff TASK-1 and confirm handoff", "voice"); compare(actualController.pendingDecision, null);
            actualController.receiveText("handoff TASK-1", "voice"); compare(actualController.serial, before);
            verify(actualController.message.indexOf("TASK-1") >= 0);
            actualController.receiveText("confirm handoff WRONG-1", "voice"); compare(actualController.serial, before);
            actualController.receiveText("confirm handoff TASK-1", "voice"); compare(actualController.serial, before + 1);
            compare(actualController.commandArguments[actualController.commandArguments.length - 1], "voice");
            actualController.receiveText("confirm handoff TASK-1", "voice"); compare(actualController.serial, before + 1);
        }
        function test_spoken_mode_also_allows_an_explicit_typed_confirmation() {
            actualController.handoffConfirmation = "spoken";
            const before = actualController.serial;
            actualController.receiveText("handoff TASK-1", "manual");
            actualController.receiveText("confirm handoff TASK-1", "manual"); compare(actualController.serial, before + 1);
            compare(actualController.commandArguments[actualController.commandArguments.length - 1], "manual");
        }
        function test_direct_queues_only_a_resolved_advertised_command() {
            actualController.handoffConfirmation = "direct";
            const before = actualController.serial;
            actualController.receiveText("do not hand TASK-1 to factory", "voice"); compare(actualController.serial, before);
            const duplicate = task(); duplicate.id = "other";
            actualController.items = [task(), duplicate];
            actualController.receiveText("handoff TASK-1", "voice"); compare(actualController.serial, before);
            actualController.items = [task()]; actualController.stale = true;
            actualController.receiveText("handoff TASK-1", "voice"); compare(actualController.serial, before);
            actualController.stale = false;
            actualController.receiveText("hand TASK-1 to factory", "voice"); compare(actualController.serial, before + 1);
            compare(actualController.pendingDecision, null);
            compare(actualController.commandArguments[actualController.commandArguments.length - 1], "voice");
        }
        function test_modes_never_override_strong_or_unavailable_actions() {
            for (const mode of ["click", "spoken", "direct"]) {
                actualController.handoffConfirmation = mode;
                const unsupported = task(); unsupported.actions[0].confirmation = "strong";
                actualController.items = [unsupported];
                const before = actualController.serial;
                actualController.decide(unsupported, "handoff", "manual");
                actualController.receiveText("handoff TASK-1", "voice"); compare(actualController.serial, before);
                compare(actualController.pendingDecision, null);
            }
        }
        function test_revisions_expiry_cancel_and_settings_invalidate_confirmation() {
            actualController.handoffConfirmation = "spoken";
            const before = actualController.serial;
            actualController.receiveText("handoff TASK-1", "voice");
            const revised = task(); revised.revision = "r2"; actualController.items = [revised];
            compare(actualController.pendingDecision, null);
            actualController.receiveText("confirm handoff", "voice"); compare(actualController.serial, before);
            actualController.receiveText("handoff TASK-1", "voice");
            actualController.pendingDecision = {item:task(), mode:"spoken", expiresAt:0};
            actualController.receiveText("confirm handoff", "voice"); compare(actualController.serial, before);
            actualController.receiveText("handoff TASK-1", "voice");
            actualController.receiveText("cancel handoff", "voice"); compare(actualController.pendingDecision, null);
            actualController.receiveText("handoff TASK-1", "voice"); actualController.handoffConfirmation = "direct";
            compare(actualController.pendingDecision, null); compare(actualController.serial, before);
            actualController.handoffConfirmation = "spoken"; actualController.receiveText("handoff TASK-1", "voice");
            actualController.invalidateConnection(); compare(actualController.pendingDecision, null);
        }
        function test_settings_choice_writes_saved_configuration_and_uses_theme_controls() {
            const choice = findChild(settings, "actionConfirmationChoice"); verify(choice !== null);
            compare(choice.count, 3); compare(choice.currentIndex, 0);
            for (const index of [1, 2, 0]) {
                choice.forceActiveFocus();
                mouseClick(choice);
                if (index === 0) keyClick(Qt.Key_Home); else keyClick(Qt.Key_Down);
                keyClick(Qt.Key_Return);
                compare(actualController.confirmationMode, ["click", "spoken", "direct"][index]);
                verify(findChild(settings, "actionConfirmationHelp").text.length > 30);
                const captures = Quickshell.env("MIILO_HANDOFF_CAPTURE_DIR");
                if (captures) grabImage(settings).save(captures + "/" + actualController.confirmationMode + ".png");
            }
            actualController.handoffConfirmation = "spoken"; compare(choice.currentIndex, 1);
            actualController.handoffConfirmation = "invalid"; compare(choice.currentIndex, 0);
            compare(choice.Accessible.name, "Action confirmation");
        }
        function test_muting_disarming_staleness_and_disappearance_clear_pending() {
            actualController.handoffConfirmation = "spoken";
            const before = actualController.serial;
            actualController.receiveText("handoff TASK-1", "voice");
            voiceSession.muted = true; compare(actualController.pendingDecision, null);
            voiceSession.muted = false; actualController.receiveText("confirm handoff", "voice");
            compare(actualController.serial, before);
            actualController.receiveText("handoff TASK-1", "voice");
            voiceSession.armed = false; compare(actualController.pendingDecision, null);
            voiceSession.armed = true; actualController.receiveText("handoff TASK-1", "voice");
            actualController.stale = true; compare(actualController.pendingDecision, null);
            actualController.stale = false; actualController.receiveText("handoff TASK-1", "voice");
            actualController.items = []; compare(actualController.pendingDecision, null);
            compare(actualController.serial, before);
            actualController.active = true; tryCompare(actualController, "busy", false);
            actualController.items = [task()]; actualController.stale = false;
            actualController.receiveText("handoff TASK-1", "voice");
            actualController.active = false; compare(actualController.pendingDecision, null);
        }
        function test_provider_revocation_clears_a_staged_handoff() {
            actualController.receiveText("handoff TASK-1", "voice");
            const revoked = task(); revoked.actions[0].available = false;
            actualController.items = [revoked]; compare(actualController.pendingDecision, null);
            const before = actualController.serial;
            actualController.confirmDecision("manual"); compare(actualController.serial, before);
            actualController.handoffConfirmation = "direct";
            actualController.decide(task(), "handoff", "voice"); compare(actualController.serial, before);
        }
        function test_retry_retains_the_authorized_request_after_a_policy_change() {
            actualController.handoffConfirmation = "direct";
            actualController.receiveText("handoff TASK-1", "voice");
            const before = actualController.serial;
            const original = JSON.stringify(actualController.retryArguments);
            tryCompare(actualController, "busy", false);
            actualController.handoffConfirmation = "click";
            actualController.retry();
            compare(actualController.serial, before);
            compare(JSON.stringify(actualController.commandArguments), original);
        }
        function test_zz_persist_selected_mode() { actualController.handoffConfirmation = "spoken"; }
    }
}
