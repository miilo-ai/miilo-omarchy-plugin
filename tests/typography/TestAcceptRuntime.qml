import QtQuick
import QtTest
import Quickshell
import "../../ui/components/intake" as Intake
Item {
    Intake.InboxController {id:controller;program:Quickshell.env("MIILO_INTAKE_TEST_CLI")}
    TestCase {
        name:"MiiloAcceptRuntime";when:true
        onCompletedChanged:if(completed)console.log(qtest_results.failCount===0?"MIILO_INBOX_RUNTIME_OK":"MIILO_INBOX_RUNTIME_FAILED")
        function test_published_cli_accept_obeys_confirmation(){
            controller.handoffConfirmation=Quickshell.env("MIILO_INTAKE_TEST_MODE");
            controller.transport="socket";controller.socketFile=Quickshell.env("MIILO_INTAKE_TEST_SOCKET");controller.active=true;
            tryVerify(()=>!controller.stale&&controller.items.length===1,15000);
            const before=controller.serial;
            verify(controller.receiveText("accept synthetic-task","voice"));
            if(controller.confirmationMode!=="direct"){
                compare(controller.serial,before);verify(controller.isPendingDecision(controller.items[0]));
                controller.refresh();tryVerify(()=>!controller.stale&&!controller.busy,15000);
                compare(controller.items[0].extensions["io.miilo.intake"].decision,"pending");
                compare(controller.items[0].extensions["io.miilo.intake"].execution,"not_started");
                controller.receiveText("confirm handoff synthetic-task","voice");compare(controller.serial,before);
                controller.receiveText("confirm acceptance synthetic-task","voice");
                if(controller.confirmationMode==="click"){
                    compare(controller.serial,before);controller.confirmDecision("manual");
                }
            }
            tryVerify(()=>!controller.stale&&controller.items[0].extensions["io.miilo.intake"].decision==="accepted",15000);
            compare(controller.items[0].extensions["io.miilo.intake"].execution,"queued");
            const serial=controller.serial;
            controller.receiveText("confirm acceptance synthetic-task","voice");compare(controller.serial,serial);
            controller.active=false;
        }
    }
}
