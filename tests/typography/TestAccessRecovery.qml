import QtQuick
import QtTest
import Quickshell.Io
import "../../vendor/owl" as Owl
import "../../ui/components" as Miilo

Item {
    id: root
    width: 600; height: 400
    property string scratchPath: ""
    property int recoveries: 0
    Miilo.ObservationFeed { id: feed; active: false; program: root.scratchPath + "/helper" }
    Miilo.AccessRecovery { id: access; active: false; helper: root.scratchPath + "/helper"; onRecovered: { root.recoveries++; feed.refresh(); } }
    Owl.MiiloTypography {id: typeSystem}
    QtObject {id: palette;property var typography: typeSystem;function ink(name){return name==="background"?"#18202c":"#b9d9ff"}}
    Miilo.InteractionTheme {id: theme;widget: palette}
    Item {id: panel;width:560;height:160;Miilo.RecoveryNotice {id: notice;width: parent.width;theme: theme;access: access;feed: feed}}
    Component {id: configuredComponent;Miilo.AccessRecovery {environmentHelper:"";configurationPath:root.scratchPath+"/access.json"}}
    Loader {id:configured;active:false;sourceComponent:configuredComponent}
    Process { id: setup; property var setupArgs: []; command: [root.scratchPath + "/helper"].concat(setup.setupArgs) }
    TestCase {
        name: "AccessRecovery"; when: true
        onCompletedChanged: if(completed)console.log(qtest_results.failCount===0?"MIILO_ACCESS_RECOVERY_OK":"MIILO_ACCESS_RECOVERY_FAILED")
        function configure(args) {setup.setupArgs=args;setup.running=true;tryCompare(setup,"running",false);}
        function status(value) {configure(["set-status",value]);access.refresh();}
        function observation(value) {tryCompare(feed,"busy",false);configure(["set-feed",JSON.stringify(value)]);feed.refresh();}
        function init() { console.log("ACCESS_TEST_START",name);
            access.active=false;feed.active=false;panel.visible=true;
            configure(["set-status",'{"schemaVersion":1,"state":"locked"}']);configure(["cancel","false"]);configure(["delay","0"]);
            configure(["set-feed",'{"status":"ready","snapshot":{"providers":[]}}']);
            access.helper=root.scratchPath+"/helper";access.state="checking";root.recoveries=0;
            access.active=true;tryCompare(access,"state","locked");tryCompare(access,"busy",false);
        }
        function test_unlock_is_explicit_and_recovery_refreshes_feed() {
            wait(100);compare(access.state,"locked");compare(root.recoveries,0);
            feed.active=true;tryCompare(feed,"stale",false);
            configure(["set-feed",'{"status":"ready","snapshot":{"providers":[{"id":"p","name":"Recovered system"}]}}']);
            access.requestUnlock();tryCompare(access,"state","ready");compare(root.recoveries,1);
            tryVerify(()=>feed.snapshot.snapshot.providers.length===1);
            access.refresh();wait(100);compare(root.recoveries,1);
        }
        function test_cancel_stays_locked_without_reprompt() {
            configure(["cancel","true"]);access.requestUnlock();tryCompare(access,"busy",false);
            compare(access.state,"locked");compare(root.recoveries,0);verify(access.canUnlock);
            access.refresh();wait(100);compare(access.state,"locked");compare(root.recoveries,0);
        }
        function test_missing_malformed_and_unsupported_adapters_fail_closed() {
            status("not-json");tryCompare(access,"state","unavailable");verify(!access.canUnlock);
            status('{"schemaVersion":2,"state":"ready"}');wait(100);compare(access.state,"unavailable");
            status('{"schemaVersion":1,"state":"unknown"}');wait(100);compare(access.state,"unavailable");
            access.helper=root.scratchPath+"/missing";access.state="checking";access.refresh();tryCompare(access,"state","unavailable",7000);
            access.helper="relative-helper";compare(access.state,"unavailable");verify(!access.canUnlock);
            access.helper="";compare(access.state,"unsupported");verify(!access.canUnlock);
            compare(root.recoveries,0);
        }
        function test_ready_after_external_unlock_is_detected() {
            status('{"schemaVersion":1,"state":"ready"}');tryCompare(access,"state","ready");compare(root.recoveries,1);
        }
        function test_empty_failed_feed_keeps_only_historical_system_names() {
            feed.active=true;tryCompare(feed,"stale",false);
            observation({status:"ready",snapshot:{providers:[{id:"p",name:"Sample system"}]}});
            tryVerify(()=>feed.previousSystems.length===1);
            observation({status:"partial",errors:["Access unavailable"],snapshot:{providers:[],workItems:[]}});
            tryCompare(feed,"degraded",true);compare(feed.previousSystems[0],"Sample system");
            compare(feed.snapshot.snapshot.providers.length,0,"Never fabricate current systems or action authority");
            observation({status:"ready",snapshot:{providers:[]}});
            tryCompare(feed,"degraded",false);compare(feed.previousSystems.length,0,"Successful removal clears history");
        }
        function test_refresh_during_inflight_read_is_queued() {
            feed.active=true;tryCompare(feed,"busy",false);
            configure(["delay","0.2"]);feed.refresh();verify(feed.busy);
            feed.refresh();verify(feed.pendingRefresh);
            tryVerify(()=>!feed.busy&&!feed.pendingRefresh,2000);
            compare(feed.stale,false);
        }
        function test_configuration_is_loaded_after_recreation_and_changes_are_observed() {
            configure(["set-config",JSON.stringify({schemaVersion:1,helper:root.scratchPath+"/helper"})]);
            configured.active=true;tryCompare(configured.item,"state","locked");
            configured.active=false;wait(20);configured.active=true;tryCompare(configured.item,"state","locked");
            configure(["set-config","bad-json"]);tryCompare(configured.item,"state","unavailable");verify(!configured.item.canUnlock);
            configure(["delete-config"]);tryCompare(configured.item,"state","unsupported");
            configured.active=false;
        }
        function test_hidden_panel_reopens_with_recovered_state() {
            panel.visible=false;
            status('{"schemaVersion":1,"state":"ready"}');tryCompare(access,"state","ready");
            panel.visible=true;wait(30);compare(root.recoveries,1);verify(!findChild(notice,"recovery-unlock").visible);
        }
        function test_notice_alignment_and_native_action() {
            wait(100);verify(notice.visible);
            const button=findChild(notice,"recovery-unlock"),label=findChild(notice,"recovery-message");
            verify(button.visible);verify(button.enabled);compare(label.text,"Credentials locked");
            const middle=item=>item.mapToItem(notice,0,item.height/2).y;
            verify(Math.abs(middle(button)-middle(label))<2,"Label and action share the same vertical center");
            notice.leftHanded=true;wait(50);
            verify(button.mapToItem(notice,0,0).x<label.mapToItem(notice,0,0).x,"Respect left-handed action placement");
            notice.leftHanded=false;
            button.clicked();tryCompare(access,"state","ready");wait(50);
            verify(!button.visible);
        }
        function cleanup() { configured.active=false;console.log("ACCESS_TEST_END",qtest_results.functionName,qtest_results.failCount,access.state,access.busy);access.active=false;feed.active=false;tryCompare(access,"busy",false);}
    }
}
