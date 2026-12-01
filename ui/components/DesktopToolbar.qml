import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "onboarding/controls" as Controls

RowLayout {
    id: root
    required property var theme
    property bool busy: false
    property string activeSection: ""
    property var voiceSession: null
    property string voiceOutputPhase: ""
    property bool voiceReady: false
    property bool overviewAvailable: false
    signal overviewRequested()
    signal inboxRequested()
    signal localRequested()
    signal remoteRequested()
    signal refreshRequested()
    signal settingsRequested(string section)
    signal systemsRequested()
    signal chatRequested()
    signal voiceRequested()
    spacing: 4
    MiiloWordmark {
        objectName: "titleWordmark"
        ink: root.theme.foreground
        Layout.preferredWidth: Layout.preferredHeight * 184 / 72
        Layout.preferredHeight: root.theme.typography.size("body") * 2
    }
    TypeText {
        objectName: "productNameLabel"
        typography: root.theme.typography
        role: "body"
        lineHeight: 1
        verticalAlignment: Text.AlignVCenter
        Layout.preferredHeight: 36
        Layout.leftMargin: 4
        text: "One"
        wrapMode: Text.NoWrap
        Layout.minimumWidth: implicitWidth
        color: root.theme.foreground
        Layout.alignment: Qt.AlignVCenter
    }
    Controls.Action {
        objectName: "overviewButton"
        context: ({theme: root.theme, widget: root.theme.widget}); text: "Overview"
        visible: root.overviewAvailable
        onClicked: root.overviewRequested()
    }
    Item { Layout.fillWidth: true }
    VoiceStatus { theme: root.theme; compact:root.width<600; configured:root.voiceReady; voice: root.voiceSession; outputPhase: root.voiceOutputPhase; onStartRequested: root.chatRequested() }
    ToolbarButton {
        id: addButton
        objectName: "addSystemButton"
        theme: root.theme; kind: "add"; label: "Add system"
        enabled: !root.busy
        onClicked: addMenu.open()
        Menu {
            id: addMenu
            y: addButton.height
            MenuItem { text: "Local sessions"; onTriggered: root.localRequested() }
            MenuItem { text: "Remote system"; onTriggered: root.remoteRequested() }
        }
    }
    ToolbarButton {
        objectName: "refreshSystemsButton"
        theme: root.theme; kind: "refresh"; label: "Refresh systems"
        enabled: !root.busy
        onClicked: root.refreshRequested()
    }
    ToolbarButton {
        id: menuButton
        objectName: "systemMenuButton"
        theme: root.theme; kind: "menu"; label: "Miilo One menu"
        enabled: !root.busy
        onClicked: settingsMenu.open()
        Menu {
            id: settingsMenu
            y: menuButton.height
            MenuItem { text: "Inbox"; onTriggered: root.inboxRequested() }
            MenuItem { text: "Systems"; checkable: true; autoExclusive: true; checked: root.activeSection === "filters"; onTriggered: root.systemsRequested() }
            MenuItem { text: "Appearance"; checkable: true; autoExclusive: true; checked: root.activeSection === "appearance"; onTriggered: root.settingsRequested("appearance") }
            MenuItem { text: "Connections"; checkable: true; autoExclusive: true; checked: root.activeSection === "systems"; onTriggered: root.settingsRequested("systems") }
            MenuItem { text: "Pair computer"; checkable: true; autoExclusive: true; checked: root.activeSection === "pair"; onTriggered: root.settingsRequested("pair") }
            MenuItem { text: "Chat model"; checkable: true; autoExclusive: true; checked: root.activeSection === "chat"; onTriggered: root.settingsRequested("chat") }
            MenuItem { text: "Voice"; onTriggered: root.settingsRequested("voice") }
            MenuItem { text: "Workers"; checkable:true;autoExclusive:true;checked:root.activeSection === "workers"; onTriggered: root.settingsRequested("workers") }
            MenuItem { text: "About"; checkable: true; autoExclusive: true; checked: root.activeSection === "about"; onTriggered: root.settingsRequested("about") }
            MenuItem { text: "Notifications"; checkable: true; autoExclusive: true; checked: root.activeSection === "notifications"; onTriggered: root.settingsRequested("notifications") }
            MenuItem { text: "Overview"; onTriggered: root.overviewRequested() }
        }
    }
    function focusAdd() { addButton.forceActiveFocus() }
}
