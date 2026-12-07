import QtQuick
import QtTest
import Quickshell
import "../../ui/components" as Miilo
import "../../ui/components/intake" as Intake
import "../../vendor/owl" as Owl
Item {
    width:650;height:900
    property bool initialAllowance:false
    Component.onCompleted:initialAllowance=controller.allowUnencryptedHttp
    Owl.MiiloTypography {id:typography}
    QtObject {id:palette;function ink(name){return name==="background"?"#18202c":"#b9d9ff"}}
    Miilo.InteractionTheme {id:fixtureTheme;widget:palette;typography:typography}
    QtObject {id:context;property var theme:fixtureTheme;property var widget:palette}
    Intake.InboxController {id:controller;program:"/bin/echo"}
    Intake.InboxSettings {id:settings;width:650;context:context;controller:controller}
    SignalSpy {id:started;target:null;signalName:"started"}
    TestCase {
        name:"MiiloIntakeTransport";when:true
        onCompletedChanged:if(completed)console.log(qtest_results.failCount===0?"MIILO_TRANSPORT_OK":"MIILO_TRANSPORT_FAILED")
        function init(){started.target=findChild(controller,"intakeRequest");controller.active=false;controller.invalidateConnection();controller.transport="http";controller.endpoint="http://factory.test:3710";controller.tokenFile="/synthetic/token";controller.setAllowUnencryptedHttp(false);started.clear();}
        function cleanup(){controller.invalidateConnection();wait(20);}
        function test_a_saved_consent_survives_restart(){compare(initialAllowance,Quickshell.env("MIILO_INTAKE_PERSIST_CHECK")==="1");}
        function test_remote_http_never_starts_a_process_without_consent(){
            controller.refresh();compare(controller.busy,false);wait(100);compare(started.count,0);
            verify(controller.error.indexOf("unencrypted HTTP")>=0);
            controller.retryArguments=["list"];controller.retry();wait(100);compare(started.count,0);
        }
function test_mutation_and_retry_are_blocked_before_cli_launch(){
    controller.handoffConfirmation="direct";
    controller.items=[{providerId:"synthetic",id:"task",revision:"one",health:"healthy",extensions:{"io.miilo.intake":{version:1,source:{connectionId:"test",externalId:"TASK-1",revision:"one"},workflowId:"test",synchronization:"not_required",decision:"pending",execution:"not_started"}},actions:[{id:"intake.accept",available:true,risk:"bounded",confirmation:"explicit"}]}];
    controller.stale=false;verify(controller.receiveText("accept TASK-1","voice"));
    wait(100);compare(started.count,0);compare(controller.busy,false);
    controller.retry();wait(100);compare(started.count,0);
}
function test_staged_confirmations_cannot_bypass_transport_policy(){
    for(const mode of ["click","spoken"]){
        controller.invalidateConnection();controller.handoffConfirmation=mode;
        controller.items=[{providerId:"synthetic",id:"task",revision:"one",health:"healthy",extensions:{"io.miilo.intake":{version:1,source:{connectionId:"test",externalId:"TASK-1",revision:"one"},workflowId:"test",synchronization:"not_required",decision:"pending",execution:"not_started"}},actions:[{id:"intake.accept",available:true,risk:"bounded",confirmation:"explicit"}]}];
        controller.stale=false;controller.receiveText("accept TASK-1","voice");
        verify(controller.pendingDecision!==null);
        if(mode==="click")controller.confirmDecision("manual");
        else controller.receiveText("confirm acceptance TASK-1","voice");
        wait(100);compare(started.count,0);compare(controller.busy,false);
    }
}
        function test_toggle_allows_only_its_exact_endpoint_and_can_be_revoked(){
            const toggle=findChild(settings,"allowUnencryptedHttp");verify(toggle.visible);compare(toggle.checked,false);
            mouseClick(toggle);compare(controller.allowUnencryptedHttp,true);
            controller.refresh();tryCompare(started,"count",1);tryCompare(controller,"busy",false);
for(const endpoint of ["http://other-factory.test:3710","http://factory.test:3711","http://factory.test:3710/v2"]){
    controller.endpoint=endpoint;compare(controller.allowUnencryptedHttp,false);
    controller.refresh();wait(100);compare(started.count,1);
}
            controller.endpoint="http://factory.test:3710";compare(controller.allowUnencryptedHttp,true);
            mouseClick(toggle);compare(controller.allowUnencryptedHttp,false);
            controller.refresh();wait(100);compare(started.count,1);
        }
        function test_localhost_https_and_socket_are_positive_controls(){
            for(const endpoint of ["http://localhost:3710","http://127.0.0.1:3710","http://[::1]:3710","https://factory.test:3710"]){
                controller.endpoint=endpoint;const before=started.count;
                controller.refresh();tryCompare(started,"count",before+1);tryCompare(controller,"busy",false);
            }
            controller.transport="socket";controller.socketFile="/synthetic/intake.sock";
            const before=started.count;controller.refresh();tryCompare(started,"count",before+1);tryCompare(controller,"busy",false);
        }
        function test_zz_persist_endpoint_consent(){controller.endpoint="http://factory.test:3710";controller.setAllowUnencryptedHttp(true);}
    }
}
