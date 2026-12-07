import QtQuick

// Voice-session lifecycle adapter; the controller stays independent of capture.
Item {
    id: root
    required property var controller
    required property var session
    Connections {
        target: root.session
        function onArmedChanged() { if (!root.session.armed) root.controller.cancelDecision(); }
        function onMutedChanged() { if (root.session.muted) root.controller.cancelDecision(); }
    }
}
