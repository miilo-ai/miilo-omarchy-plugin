import QtQuick
import QtTest
import "../../ui/components" as Miilo
Item {
    id: root
    width: 600; height: 400
    property int progress: -1
    property string scratchPath: ""
    Component {
        id: surfaceComponent
        Miilo.MiiloSurface {
            width: 600; height: 400; active: false; expanded: true
            nativeControls: true
            widgetPath: root.scratchPath + "/host.owl"
        }
    }
    Loader { id: surface; active: false; visible: false; sourceComponent: surfaceComponent }
    TestCase {
        name: "SurfaceLifecycle"
        when: true
        onCompletedChanged: if(completed) console.log(qtest_results.failCount===0?"MIILO_SURFACE_LIFECYCLE_OK":"MIILO_SURFACE_LIFECYCLE_FAILED")
        function cleanup() { console.log("LIFECYCLE_PROGRESS",root.progress,surface.item ? surface.item.widget.error : "no-item",surface.children.length); }
        function test_live_surface_still_initializes_native_controls_and_screen() {
            surface.active=true;
            tryVerify(()=>surface.item && surface.item.widget.program!==null,2000);
            tryCompare(surface.item.widget,"screenOpen",true);
            tryVerify(()=>surface.item.viewValue("nativeControls")===true);
            surface.active=false;wait(10);
        }
        function test_pending_program_initialization_is_cancelled_on_teardown() {
            for(let i=0;i<60;i++) {
                root.progress=i;surface.active=true;
                tryVerify(()=>surface.item && surface.item.widget.program!==null,2000);
                surface.item.widget.load();
                surface.active=false;
                wait(2);
            }
            gc();wait(50);
            compare(surface.item,null);compare(surface.children.length,0);
        }
    }
}
