import QtQuick
import QtTest
import Quickshell
import "../../ui/components" as Miilo
import "../../ui/components/intake" as Intake
import "../../vendor/owl" as Owl
Item {
    id: fixture
    width: 650; height: 600
    Owl.MiiloTypography { id: typography }
    QtObject {id: palette; property color accentColor: "#7aa2f7"; function ink(name) { return name === "accent" ? accentColor : name === "background" ? "#18202c" : "#b9d9ff" }}
    Miilo.InteractionTheme {id:theme;widget:palette;typography:typography}
    QtObject {
        id: controller
        property bool configured: true
        property bool stale: false
        property bool busy: false
        property string error: ""
        property string message: ""
        property var retryArguments: []
        property string endpoint: ""
        property string tokenFile: ""
        property var items: [{providerId:"custom",id:"task",title:"<img src='http://127.0.0.1:9/no'>",summary:"Synthetic task",revision:"r1",health:"healthy",extensions:{"io.miilo.intake":{version:1,source:{connectionId:"source",externalId:"task",revision:"source-r1"},workflowId:"project",synchronization:"not_required",decision:"pending",execution:"not_started"}},actions:[{id:"intake.accept",available:true,risk:"bounded",confirmation:"explicit"},{id:"intake.defer",available:true,risk:"bounded",confirmation:"explicit"},{id:"intake.dismiss",available:true,risk:"bounded",confirmation:"explicit"}]}]
        property string chosen: ""
        function refresh() {}
        function retry() {}
        property var pendingDecision: null
        function isPendingDecision(item) { return pendingDecision !== null && item.id === pendingDecision.id }
        function cancelDecision() { pendingDecision = null }
        function confirmDecision() { chosen = "handoff"; pendingDecision = null }
        function decide(item,action) { if (action === "handoff") pendingDecision = Object.assign({action:action},item); else chosen=action }
    }
    Intake.InboxController { id: actualController; active: false }
    Intake.InboxPanel {id:panel;anchors.fill:parent;theme:theme;controller:controller}
    SignalSpy { id: backSpy; target: panel; signalName: "backRequested" }
    TestCase {
        name: "MiiloInbox"
        when: true
        onCompletedChanged: if (completed) console.log(qtest_results.failCount === 0 ? "MIILO_INBOX_OK" : "MIILO_INBOX_FAILED")
        function cleanup() { console.log("INBOX_CASE", qtest_results.functionName, qtest_results.failed ? "FAILED" : "passed"); }
        function test_actions_and_stale_state() {
            const accept=findChild(panel,"intakeAccept");verify(accept!==null);verify(accept.enabled);
            mouseClick(accept);compare(controller.chosen,"accept");
            controller.stale=true;verify(!accept.enabled);controller.stale=false;
            verify(panel.height>0);compare(panel.theme.surface,theme.surface);
        }
        function test_manual_status_and_handoff_need_explicit_confirmation() {
            const original = controller.items;
            const task = JSON.parse(JSON.stringify(original[0]));
            task.extensions["io.miilo.intake.work"] = {version:1,owner:"manual",sourceStatus:"In Review <b>literal</b>",sourceCategory:"in_progress",linksStatus:"available",links:[]};
            task.actions = [{id:"intake.handle",available:true,risk:"bounded",confirmation:"explicit"},{id:"intake.release",available:true,risk:"bounded",confirmation:"explicit"},{id:"intake.handoff",available:true,risk:"bounded",confirmation:"explicit"},{id:"intake.accept",available:false,risk:"bounded",confirmation:"explicit",unavailableReason:"Use handoff"}];
            controller.items = [task]; controller.chosen = "";
            wait(20);
            const owner = findChild(panel,"intakeOwnership");verify(owner !== null);verify(owner.visible);verify(owner.text.indexOf("Owner: You") >= 0);verify(owner.text.indexOf("In Review <b>literal</b>") >= 0);compare(owner.textFormat,Text.PlainText);
            const handoff = findChild(panel,"intakeHandoff");verify(handoff !== null);verify(handoff.visible);
            mouseClick(handoff);compare(controller.chosen,"");
            const confirm = findChild(panel,"intakeConfirmDecision");verify(confirm !== null);verify(confirm.visible);
            mouseClick(confirm);compare(controller.chosen,"handoff");
            controller.chosen = "";
            mouseClick(findChild(panel,"intakeDetails"));
            const release = findChild(panel,"intakeRelease");verify(release.visible);mouseClick(release);compare(controller.chosen,"release");
            controller.items = original;wait(10);
        }
        function test_active_queue_and_compact_actions() {
            const original = controller.items;
            const active = JSON.parse(JSON.stringify(original[0]));
            active.nativeUrl = "https://example.invalid/tasks/1";
            const closed = JSON.parse(JSON.stringify(active));
            closed.id = "closed"; closed.lifecycle = "complete";
            controller.items = [closed, active]; wait(20);
            compare(panel.activeItems.length, 1);
            const open = findChild(panel,"intakeOpen");
            const accept = findChild(panel,"intakeAccept");
            const status = findChild(panel,"intakeStatus");
            verify(open.visible);verify(accept.visible);
            compare(open.mapToItem(panel,0,0).y, accept.mapToItem(panel,0,0).y);
            const title=findChild(panel,"intakeTitle");
            const badge=findChild(panel,"intakeStatusBadge");
            compare(badge.parent,title.parent);
            verify(badge.mapToItem(panel,0,0).x >= title.mapToItem(panel,0,0).x+title.width);
            compare(open.label,"Open ticket");compare(accept.label,"Accept task");
            compare(accept.width,theme.controlHeight);verify(accept.emphasized);
            compare(status.verticalAlignment,Text.AlignVCenter);
            compare(status.horizontalAlignment,Text.AlignHCenter);
            compare(status.height,badge.height);compare(status.lineHeight,1);
            verify(!findChild(panel,"intakeDismiss").visible);
            mouseClick(findChild(panel,"intakeDetails"));
            verify(findChild(panel,"intakeDismiss").visible);
            controller.items = [closed];wait(20);
            compare(panel.activeItems.length,0);verify(findChild(panel,"intakeEmpty").visible);
            controller.items=original;wait(20);
        }
        function test_attention_badge_follows_live_accent_without_control_padding() {
            const status=findChild(panel,"intakeStatus");
            const badge=findChild(panel,"intakeStatusBadge");
            compare(status.color,theme.accent);compare(badge.color,theme.selectedFill);
            const original=palette.accentColor;
            palette.accentColor="#9ece6a";wait(20);
            compare(status.color,Qt.color("#9ece6a"));compare(badge.color,theme.selectedFill);
            verify(badge.height<theme.controlHeight);
            compare(status.height,badge.height);compare(status.verticalAlignment,Text.AlignVCenter);
            palette.accentColor=original;
        }
        function test_inline_inbox_back_button() {
            backSpy.clear();
            const back=findChild(panel,"intakeBack");verify(back!==null);verify(back.visible);
            compare(back.label,"Back to overview");mouseClick(back);compare(backSpy.count,1);
            const heading=findChild(panel,"intakeHeading");verify(heading!==null);
            for (const scale of [1, 1.25]) {
                typography.textScale=scale;wait(20);
                compare(heading.lineHeight,1);compare(heading.verticalAlignment,Text.AlignVCenter);
                compare(heading.mapToItem(panel,0,heading.height/2).y,back.mapToItem(panel,0,back.height/2).y);
                verify(heading.height>=heading.contentHeight);
            }
            typography.textScale=1;
        }
        function test_actions_remain_inside_narrow_and_wide_rows() {
            const originalWidth=fixture.width;
            for (const width of [420, 650, 1000]) {
                fixture.width=width;wait(30);
                for (const name of ["intakeAccept","intakeDetails"]) {
                    const button=findChild(panel,name);
                    const point=button.mapToItem(panel,0,0);
                    verify(point.x>=0, name+" starts outside "+width);verify(point.x+button.width<=width+1, name+" ends at "+(point.x+button.width)+" in "+width);
                }
            }
            fixture.width=originalWidth;
        }
        function test_controller_configuration_loads_without_starting_capture() {
            if (Quickshell.env("MIILO_INTAKE_PERSIST_CHECK") === "1") compare(actualController.socketFile,"/example/intake.sock");
            actualController.transport="socket";actualController.socketFile="/example/intake.sock";
            compare(actualController.configured,true);compare(actualController.busy,false);
        }
        function test_literal_source_text() {
            const title=findChild(panel,"intakeTitle");verify(title!==null);
            compare(title.text,controller.items[0].title);compare(title.textFormat,Text.PlainText);
        }
    }
}
