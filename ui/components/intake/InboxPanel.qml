pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import ".." as Miilo
import "../onboarding/controls" as Controls
import "IntakeState.js" as Intake

ColumnLayout {
    id: root
    required property var theme
    required property var controller
    property bool leftHanded: false
    readonly property var widget: ({ink: function(name) { return name === "muted" ? root.theme.foreground : root.theme.foreground; }})
    readonly property var activeItems: Intake.activeItems(controller.items)
    signal backRequested()
    signal settingsRequested()
    spacing: theme.sectionGap
    RowLayout {
        Layout.fillWidth: true
        spacing: root.theme.gap
        Miilo.ToolbarButton { objectName: "intakeBack"; theme: root.theme; kind: "back"; label: "Back to overview"; onClicked: root.backRequested() }
        Miilo.TypeText {
            objectName: "intakeHeading"
            typography: root.theme.typography; text: "Inbox"; color: root.theme.foreground
            font.weight: Font.DemiBold; lineHeight: 1; wrapMode: Text.NoWrap
            verticalAlignment: Text.AlignVCenter
            Layout.fillWidth: true; Layout.preferredHeight: root.theme.controlHeight
        }
        Miilo.ToolbarButton { theme: root.theme; kind: "refresh"; label: "Refresh inbox"; enabled: root.controller.configured && !root.controller.busy; onClicked: root.controller.refresh() }
        Miilo.ToolbarButton { theme: root.theme; kind: "settings"; label: "Intake settings"; onClicked: root.settingsRequested() }
    }
    Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; Layout.fillWidth: true; visible: !root.controller.configured; text: "Connect an intake to receive tasks. You can use your own service or a manual inbox." }
    Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; Layout.fillWidth: true; visible: !!text; text: root.controller.error || root.controller.message }
    Controls.Action { context: root; visible: root.controller.retryArguments.length > 0; enabled: !root.controller.busy; text: "Retry same request"; onClicked: root.controller.retry() }
    ScrollView {
        id: scroll
        Layout.fillWidth: true; Layout.fillHeight: true; contentWidth: availableWidth; clip: true; background: null
        ColumnLayout {
            width: scroll.availableWidth; spacing: 0
            Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; visible: root.controller.configured && !root.controller.stale && root.activeItems.length === 0; objectName: "intakeEmpty"; text: "You’re all caught up" }
            Repeater {
                model: root.activeItems
                delegate: InboxRow {
                    required property var modelData
                    Layout.fillWidth: true
                    theme: root.theme
                    controller: root.controller
                    item: modelData
                    leftHanded: root.leftHanded
                }
            }
        }
    }
}
