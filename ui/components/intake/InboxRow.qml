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
    required property var item
    readonly property var work: Intake.workContext(item)
    readonly property var widget: ({ink: function() { return root.theme.foreground; }})
    property bool leftHanded: false
    property bool expanded: false
    property bool confirmingHandoff: false
    property bool linking: false
    spacing: theme.gap
    GridLayout {
        Layout.fillWidth: true
        Layout.topMargin: root.theme.gap
        Layout.bottomMargin: root.theme.gap
        columns: root.width >= 600 ? 2 : 1
        layoutDirection: root.leftHanded && columns === 2 ? Qt.RightToLeft : Qt.LeftToRight
        rowSpacing: root.theme.gap
        columnSpacing: root.theme.sectionGap
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: root.theme.gap / 2
            Miilo.TypeText {
                objectName: "intakeTitle"
                typography: root.theme.typography; color: root.theme.foreground
                text: root.item.title; font.weight: Font.DemiBold
                Layout.fillWidth: true; maximumLineCount: 2; elide: Text.ElideRight
            }
            Miilo.TypeText {
                typography: root.theme.typography; role: "small"; color: root.theme.foreground
                text: Intake.reference(root.item) + (root.work && root.work.owner === "unclaimed" && root.work.sourceStatus ? " (" + root.work.sourceStatus + ")" : "")
                Layout.fillWidth: true; maximumLineCount: 1; elide: Text.ElideRight
            }
        }
        Flow {
            Layout.fillWidth: true
            Layout.preferredWidth: implicitWidth
            Layout.alignment: (root.leftHanded ? Qt.AlignLeft : Qt.AlignRight) | Qt.AlignVCenter
            spacing: root.theme.gap
            Miilo.TypeText {
                objectName: "intakeStatus"
                typography: root.theme.typography; role: "small"; color: root.theme.foreground
                text: Intake.label(root.item)
                height: root.theme.controlHeight; verticalAlignment: Text.AlignVCenter
            }
            Controls.Action { objectName: "intakeOpen"; context: root; text: "Open"; visible: Intake.safeLink(root.item.nativeUrl); onClicked: if (!Qt.openUrlExternally(root.item.nativeUrl)) root.controller.error = "Could not open the link." }
            Controls.Action { objectName: "intakeAccept"; context: root; text: "Accept"; visible: !!Intake.advertised(root.item, "accept") && !Intake.available(root.item, "handoff"); enabled: Intake.available(root.item, "accept") && !root.controller.busy && !root.controller.stale; onClicked: root.controller.decide(root.item, "accept") }
            Controls.Action { objectName: "intakeHandoff"; context: root; text: "Hand to Factory"; visible: Intake.available(root.item, "handoff"); enabled: !root.controller.busy && !root.controller.stale; onClicked: root.confirmingHandoff = !root.confirmingHandoff }
            Controls.Action { objectName: "intakeDetails"; context: root; text: root.expanded ? "Hide details" : "Details"; selected: root.expanded; onClicked: root.expanded = !root.expanded }
        }
    }
    Miilo.TypeText {
        objectName: "intakeOwnership"
        typography: root.theme.typography; role: "small"; color: root.theme.foreground
        visible: root.work !== null && root.work.owner !== "unclaimed"
        text: root.work ? "Owner: " + ({manual:"You",factory:"Factory",unclaimed:"Unclaimed"}[root.work.owner]) + (root.work.sourceStatus ? "  |  Status: " + root.work.sourceStatus : "") : ""
        Layout.fillWidth: true; wrapMode: Text.Wrap
    }
    ColumnLayout {
        visible: root.expanded
        Layout.fillWidth: true
        spacing: root.theme.gap
        Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; text: root.item.summary; Layout.fillWidth: true; wrapMode: Text.Wrap }
        Miilo.TypeText { typography: root.theme.typography; role: "small"; color: root.theme.foreground; visible: root.work !== null && root.work.linksStatus === "unavailable"; text: "Linked work could not be checked. Activity is unknown."; Layout.fillWidth: true; wrapMode: Text.Wrap }
        Repeater {
            model: root.work ? root.work.links : []
            delegate: Controls.Action {
                required property var modelData
                context: root
                text: (modelData.kind === "pull_request" ? "Pull request" : "Branch") + (modelData.provenance === "owner_confirmed" ? " (confirmed by you)" : " (linked in source)")
                onClicked: if (Intake.safeLink(modelData.url) && !Qt.openUrlExternally(modelData.url)) root.controller.error = "Could not open the work reference."
            }
        }
        Miilo.TypeText { typography: root.theme.typography; role: "small"; color: root.theme.foreground; text: Intake.acceptReason(root.item); visible: !!text && !Intake.available(root.item, "handoff") && !(root.work && root.work.owner === "factory"); Layout.fillWidth: true; wrapMode: Text.Wrap }
        Flow {
            Layout.fillWidth: true
            spacing: root.theme.gap
            Controls.Action { objectName: "intakeHandle"; context: root; text: root.work && root.work.owner === "manual" ? "Link work" : "I’m handling this"; visible: Intake.available(root.item, "handle"); enabled: !root.controller.busy && !root.controller.stale; onClicked: { if (root.work && root.work.owner === "manual") root.linking = !root.linking; else root.controller.decide(root.item, "handle"); } }
            Controls.Action { objectName: "intakeRelease"; context: root; text: "Release ownership"; visible: Intake.available(root.item, "release"); enabled: !root.controller.busy && !root.controller.stale; onClicked: root.controller.decide(root.item, "release") }
            Controls.Action { objectName: "intakeDefer"; context: root; text: "Later (4h)"; visible: Intake.available(root.item, "defer"); enabled: !root.controller.busy && !root.controller.stale; onClicked: root.controller.decide(root.item, "defer") }
            Controls.Action { objectName: "intakeDismiss"; context: root; text: "Dismiss"; visible: Intake.available(root.item, "dismiss"); enabled: !root.controller.busy && !root.controller.stale; onClicked: root.controller.decide(root.item, "dismiss") }
        }
        RowLayout {
            visible: root.linking && Intake.available(root.item, "handle")
            Layout.fillWidth: true
            Controls.Field { id: workUrl; context: root; placeholderText: "HTTPS branch or PR URL" }
            Controls.Action { context: root; text: "Confirm link"; enabled: Intake.safeLink(workUrl.text.trim()) && !root.controller.busy && !root.controller.stale; onClicked: { root.controller.decide(root.item, "handle", "manual", workUrl.text.trim()); root.linking = false; } }
        }
    }
    ColumnLayout {
        visible: root.confirmingHandoff && Intake.available(root.item, "handoff")
        Layout.fillWidth: true
        Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; text: "Work may already be in flight. Stop or coordinate your existing work before handing this ticket to Factory."; Layout.fillWidth: true; wrapMode: Text.Wrap }
        RowLayout {
            Controls.Action { objectName: "intakeConfirmHandoff"; context: root; text: "Confirm handoff"; enabled: !root.controller.busy && !root.controller.stale; onClicked: { root.controller.decide(root.item, "handoff"); root.confirmingHandoff = false; } }
            Controls.Action { context: root; text: "Cancel"; onClicked: root.confirmingHandoff = false }
        }
    }
    Rectangle { Layout.fillWidth: true; Layout.topMargin: root.theme.gap; implicitHeight: 1; color: root.theme.line }
}
