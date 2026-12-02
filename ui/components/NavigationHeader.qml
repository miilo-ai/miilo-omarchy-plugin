import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    required property var theme
    required property string title
    property string backName: "navigationBack"
    property string titleName: "navigationTitle"
    property alias actions: actions.sourceComponent
    signal backRequested()
    spacing: theme.gap
    ToolbarButton {
        objectName: root.backName
        theme: root.theme; kind: "back"; label: "Back to overview"
        Layout.alignment: Qt.AlignVCenter
        onClicked: root.backRequested()
    }
    TypeText {
        objectName: root.titleName
        typography: root.theme.typography; role: "body"
        text: root.title; color: root.theme.foreground
        font.weight: Font.DemiBold
        lineHeight: 1; wrapMode: Text.NoWrap; elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter
        Layout.preferredHeight: Math.max(root.theme.controlHeight, implicitHeight)
    }
    Loader { id: actions; visible: item !== null; Layout.alignment: Qt.AlignVCenter }
}
