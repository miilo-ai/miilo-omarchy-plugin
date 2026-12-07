pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import ".." as Miilo
import "../onboarding/controls" as Controls
import "IntakeState.js" as Intake
import "DecisionPolicy.js" as Decision

ColumnLayout {
    id: root
    required property var theme
    required property var controller
    required property var item
    readonly property var work: Intake.workContext(item)
    readonly property bool needsAttention: Intake.label(item) === "Needs you"
    readonly property var widget: ({ink: function() { return root.theme.foreground; }})
    property bool leftHanded: false
    property bool expanded: false
    readonly property bool confirmingDecision: root.controller.isPendingDecision(root.item)
    property bool linking: false
    spacing: theme.gap
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: root.theme.gap
        Layout.bottomMargin: root.theme.gap
        layoutDirection: root.leftHanded ? Qt.RightToLeft : Qt.LeftToRight
        spacing: root.theme.sectionGap
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: root.theme.gap / 2
            Item {
                id: titleRow
                Layout.fillWidth: true
                implicitHeight: Math.max(titleText.implicitHeight, statusBadge.implicitHeight)
                Miilo.TypeText {
                    id: titleText
                    objectName: "intakeTitle"
                    width: Math.max(0, Math.min(implicitWidth, titleRow.width - statusBadge.width - root.theme.gap))
                    typography: root.theme.typography; color: root.theme.foreground
                    text: root.item.title; font.weight: Font.DemiBold
                    maximumLineCount: 2; elide: Text.ElideRight
                }
                Rectangle {
                    id: statusBadge
                    objectName: "intakeStatusBadge"
                    x: titleText.width + root.theme.gap
                    implicitWidth: statusText.implicitWidth + root.theme.gap
                    implicitHeight: statusText.implicitHeight + root.theme.gap / 2
                    radius: root.theme.radius
                    color: root.needsAttention ? root.theme.selectedFill : root.theme.hoverFill
                    Miilo.TypeText {
                        id: statusText
                        objectName: "intakeStatus"
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        lineHeight: 1
                        typography: root.theme.typography; role: "small"; color: root.needsAttention ? root.theme.accent : root.theme.foreground
                        text: Intake.label(root.item); wrapMode: Text.NoWrap
                    }
                }
            }
            Miilo.TypeText {
                typography: root.theme.typography; role: "small"; color: root.theme.foreground
                text: Intake.reference(root.item) + (root.work && root.work.owner === "unclaimed" && root.work.sourceStatus ? " (" + root.work.sourceStatus + ")" : "")
                Layout.fillWidth: true; maximumLineCount: 1; elide: Text.ElideRight
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignTop
            spacing: root.theme.gap / 2
            Miilo.ToolbarButton { objectName: "intakeOpen"; theme: root.theme; kind: "open"; label: "Open ticket"; visible: Intake.safeLink(root.item.nativeUrl); onClicked: if (!Qt.openUrlExternally(root.item.nativeUrl)) root.controller.error = "Could not open the link." }
            Miilo.ToolbarButton { objectName: "intakeAccept"; theme: root.theme; kind: "accept"; emphasized: true; label: "Accept task"; visible: !!Intake.advertised(root.item, "accept") && !Intake.available(root.item, "handoff"); enabled: Intake.available(root.item, "accept") && !root.controller.busy && !root.controller.stale; onClicked: root.controller.decide(root.item, "accept") }
            Miilo.ToolbarButton { objectName: "intakeHandoff"; theme: root.theme; kind: "handoff"; emphasized: true; label: "Hand to Factory"; visible: Intake.available(root.item, "handoff"); enabled: !root.controller.busy && !root.controller.stale; onClicked: root.controller.decide(root.item, "handoff", "manual") }
            Miilo.ToolbarButton { objectName: "intakeDetails"; theme: root.theme; kind: "more"; label: root.expanded ? "Hide details" : "Task details"; selected: root.expanded; onClicked: root.expanded = !root.expanded }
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
        visible: root.confirmingDecision
        Layout.fillWidth: true
        Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; text: root.controller.message; Layout.fillWidth: true; wrapMode: Text.Wrap }
        RowLayout {
            Controls.Action { objectName: "intakeConfirmDecision"; context: root; text: "Confirm " + Decision.name(root.controller.pendingDecision ? root.controller.pendingDecision.action : ""); enabled: !root.controller.busy && !root.controller.stale; onClicked: root.controller.confirmDecision("manual") }
            Controls.Action { context: root; text: "Cancel"; onClicked: root.controller.cancelDecision() }
        }
    }
    Rectangle { Layout.fillWidth: true; Layout.topMargin: root.theme.gap; implicitHeight: 1; color: root.theme.line }
}
