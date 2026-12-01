import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "../../ui/components" as Miilo
import "../../vendor/owl/Owl.js" as Owl

Item {
    id: root
    width: 960; height: 720
    property string scratchPath: ""
    property string source: ""
    readonly property int cycles: Number(Quickshell.env("MIILO_STABILITY_CYCLES") || 600)
    readonly property int delay: Number(Quickshell.env("MIILO_STABILITY_DELAY_MS") || 50)
    FileView {
        path: Qt.resolvedUrl("../../assets/70-miilo-fleet.owl").toString().replace("file://", "")
        onLoaded: root.source = text()
    }
    QtObject { id: feed; property string raw: JSON.stringify(root.fixture(0)) }
    Miilo.MiiloSurface {
        id: surface; anchors.fill: parent; active: false; expanded: true
        nativeControls: true; observationFeed: feed
        widgetPath: root.scratchPath + "/scene.owl"
    }
    readonly property var painted: surface.widget
    function fixture(index) {
        const actors=Array.from({length:4},(_,i)=>({_key:"a"+i,id:"a"+i,providerId:"p"+i,name:"Sample "+i,status:index%2?"working":"reviewing",health:"healthy"}));
        return {configured:true,status:"ready",observedAt:String(index),errors:[],snapshot:{providers:actors.map(a=>({id:a.providerId,name:a.name,health:"healthy"})),actors:actors,workItems:actors.map(a=>({_key:a.id+"w",id:a.id+"w",title:"Inspect sample "+index,providerId:a.providerId,_actorKeys:[a._key],lifecycle:"active",phase:"implementing",attention:"none"})),attention:[]}};
    }
    function update(index) {
        const slot=root.painted.program.globals.findIndex(g=>g.name==="feed");
        root.painted.instance.setState(slot,Owl.fromJson({ok:true,out:JSON.stringify(fixture(index)),code:0,err:""}));
    }
    function countItems(item) {
        let count=1;
        for(const child of item.children || []) count+=countItems(child);
        return count;
    }
    TestCase {
        name: "MiiloStability"
        when: root.source !== ""
        onCompletedChanged: if(completed) console.log(qtest_results.failCount===0?"MIILO_STABILITY_OK":"MIILO_STABILITY_FAILED")
        function checkpoint(index) {
            root.painted.instance.setState(root.painted.program.globals.findIndex(g=>g.name==="observatoryView"),"orbit");
            surface.visible=true;surface.active=true;root.painted.openScreen();root.width=960;
            wait(100);
            if(index===200 || index===root.cycles) {gc();wait(20);gc();wait(20);}
            compare(root.painted.problems.length,0);
            console.log("MIILO_STABILITY_CHECKPOINT",JSON.stringify({cycle:index,visualItems:root.countItems(surface),frame:root.painted.frame}));
        }
        function test_repeated_updates_navigation_and_reload() {
            verify(root.cycles>=600 && root.cycles<=20000 && root.cycles%200===0);
            tryVerify(()=>root.painted.program!==null,2000);verify(root.delay>=10 && root.delay<=1000);
            root.painted.stateRead=true;root.painted.persisted={observatoryView:"orbit"};
            root.painted.sourceText=root.source.replace(/source feed = cmd\([^\n]+/,"state feed = "+JSON.stringify({ok:true,out:JSON.stringify(root.fixture(0)),code:0,err:""}));
            root.painted.load();root.painted.openScreen();surface.active=true;
            wait(500);
            for(let i=1;i<=root.cycles;i++) {
                root.update(i);
                if(i%25===0) root.width=i%50===0?960:580;
                if(i%40===0) {surface.visible=!surface.visible;surface.active=surface.visible;}
                if(i%100===0) {root.painted.closeScreen();root.painted.openScreen();}
                if(i%200===0) {root.painted.load();root.update(i);root.painted.openScreen();}
                wait(root.delay);
                if(i%200===0) checkpoint(i);
            }
            surface.active=false;
        }
    }
}
