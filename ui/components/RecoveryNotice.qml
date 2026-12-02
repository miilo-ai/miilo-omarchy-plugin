import QtQuick
import QtQuick.Layouts
import "onboarding/controls" as Controls

ColumnLayout {
    id: root
    required property var theme
    required property var access
    required property var feed
    property bool leftHanded: false
    readonly property bool blocked: access.state === "locked" || access.state === "unavailable"
    readonly property bool degraded: feed && (feed.stale || feed.degraded)
    readonly property string message: access.state === "locked" ? "Credentials locked" : access.state === "checking" ? "Checking access" : blocked ? "Credential access unavailable" : "Connection unavailable"
    visible: blocked || degraded
    spacing: theme.gap / 2
    RowLayout {
        Layout.fillWidth: true; spacing: root.theme.gap
        layoutDirection: root.leftHanded ? Qt.RightToLeft : Qt.LeftToRight
        TypeText { objectName: "recovery-message"; elide: Text.ElideRight; Layout.fillWidth: true; typography: root.theme.typography; role: "small"; color: root.theme.foreground; text: root.message }
        RowLayout {
        layoutDirection: Qt.LeftToRight; spacing: root.theme.gap
        Controls.Action { objectName: "recovery-unlock"; context: root; text: root.access.unlocking ? "Unlocking…" : "Unlock credentials"; visible: root.access.state === "locked"; enabled: root.access.canUnlock; onClicked: root.access.requestUnlock() }
        Controls.Action { objectName: "recovery-retry"; context: root; text: "Retry"; enabled: !root.access.busy; onClicked: { root.access.refresh(); if(root.feed)root.feed.refresh(); } }
        }
    }
    TypeText {
        objectName: "recovery-history"
        Layout.fillWidth: true; typography: root.theme.typography; role: "small"; color: root.theme.foreground; wrapMode: Text.Wrap
        visible: !!root.feed && root.feed.degraded && root.feed.previousSystems.length > 0
        text: visible ? "Previously observed: " + root.feed.previousSystems.join(", ") + ". Waiting to reconnect." : ""
    }
}
