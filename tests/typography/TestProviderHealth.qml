import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "../../vendor/owl" as Owl
import "../../vendor/owl/Owl.js" as OwlJs

Item {
    id: root
    width: 760; height: 600
    property string source: ""
    Rectangle { anchors.fill: parent; color: "#1a1b26" }
    FileView {
        path: Qt.resolvedUrl("../../assets/70-miilo-fleet.owl").toString().replace("file://", "")
        onLoaded: root.source = text()
    }
    Owl.OwlWidget {
        id: subject
        width: root.width; height: root.height
        active: false; screenWidth: root.width; screenHeight: root.height
        host: Owl.OwlHost { stateDir: "/tmp/miilo-provider-health-fixture" }
        palette: OwlJs.themeFromToml('background="#1a1b26"\nforeground="#c0caf5"\naccent="#7aa2f7"')
    }
    Owl.OwlNode {
        anchors.fill: parent
        widget: subject
        node: subject.screenTree ? subject.screenTree.children[0] : null
    }
    function robot(node) {
        if (node.kind === "Canvas" && node.p.height > 25 && node.p.width === node.p.height && !node.p.fill) return node;
        for (const child of node.c || node.children || []) {
            const found = robot(child);
            if (found) return found;
        }
        return null;
    }
    function paintedRobot(item) {
        if (typeof item.inViewport === "function" && item.node && item.node.kind === "Canvas"
                && item.node.p.height > 25 && item.node.p.width === item.node.p.height && !item.node.p.fill) return item;
        for (const child of item.children || []) {
            const found = paintedRobot(child);
            if (found) return found;
        }
        return null;
    }
    TestCase {
        name: "ProviderHealth"
        when: root.source !== ""
        onCompletedChanged: if (completed) console.log(qtest_results.failCount === 0 ? "MIILO_PROVIDER_HEALTH_OK" : "MIILO_PROVIDER_HEALTH_FAILED")
        function test_rendered_health_data() {
            return [
                {tag:"healthy", health:"healthy", actor:false, diagonals:0},
                {tag:"missing", actor:false, diagonals:4},
                {tag:"unknown", health:"unknown", actor:false, diagonals:4},
                {tag:"stale", health:"stale", actor:false, diagonals:4},
                {tag:"unreachable", health:"unreachable", actor:false, diagonals:4},
                {tag:"unavailable-actor", health:"healthy", actor:true, diagonals:4}
            ];
        }
        function test_rendered_health(data) {
            subject.active = false;
            const provider = {id:"fixture", name:"Example system"};
            if (data.health !== undefined) provider.health = data.health;
            const fixture = {configured:true, errors:[], snapshot:{providers:[provider],
                actors:data.actor ? [{_key:"actor", id:"actor", providerId:"fixture", status:"working", health:"unknown"}] : [],
                workItems:[], attention:[]}};
            subject.stateRead = true;
            subject.persisted = {observatoryView:"orbit", robotMotion:"off"};
            subject.sourceText = root.source.replace(/source feed = cmd\([^\n]+/, "state feed = " + JSON.stringify({ok:true, out:JSON.stringify(fixture), code:0, err:""}));
            subject.load(); subject.openScreen(); subject.active = true; wait(150);
            tryVerify(() => { const canvas = root.paintedRobot(root); return canvas && !canvas.dirty; }, 1500, "Native robot canvas must actually paint");
            const face = root.robot(subject.screenTree);
            verify(face, "Actual provider robot must render");
            const lines = face.draw(face.p.width, face.p.height).filter(op => op.op === "line" && Math.abs(op.args[0]-op.args[2]) > .01 && Math.abs(op.args[1]-op.args[3]) > .01);
            compare(lines.length, data.diagonals);
            compare(subject.problems.length, 0);
            const captures = Quickshell.env("MIILO_PROVIDER_CAPTURE_DIR");
            if (captures) grabImage(root).save(captures + "/" + data.tag + ".png");
        }
    }
}
