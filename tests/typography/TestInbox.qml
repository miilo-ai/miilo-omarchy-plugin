import QtQuick
import QtTest
import Quickshell
import "../../ui/components" as Miilo
import "../../ui/components/intake" as Intake
import "../../vendor/owl" as Owl
Item {
    width: 650; height: 600
    Owl.MiiloTypography { id: typography }
    QtObject {id: palette; function ink(name) { return name === "background" ? "#18202c" : "#b9d9ff" }}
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
        function decide(item,action) { chosen=action }
    }
    Intake.InboxController { id: actualController; active: false }
    Intake.InboxPanel {id:panel;anchors.fill:parent;theme:theme;controller:controller}
    TestCase {
        name: "MiiloInbox"
        when: true
        onCompletedChanged: if (completed) console.log(qtest_results.failCount === 0 ? "MIILO_INBOX_OK" : "MIILO_INBOX_FAILED")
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
            const confirm = findChild(panel,"intakeConfirmHandoff");verify(confirm !== null);verify(confirm.visible);
            mouseClick(confirm);compare(controller.chosen,"handoff");
            controller.chosen = "";
            const release = findChild(panel,"intakeRelease");verify(release.visible);mouseClick(release);compare(controller.chosen,"release");
            controller.items = original;wait(10);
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
