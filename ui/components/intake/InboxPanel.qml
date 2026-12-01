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
    readonly property var widget: ({ink: function(name) { return name === "muted" ? root.theme.foreground : root.theme.foreground; }})
    signal settingsRequested()
    spacing: theme.sectionGap
    RowLayout {
        Layout.fillWidth: true
        Miilo.TypeText { typography: root.theme.typography; text: "Inbox"; color: root.theme.foreground; font.weight: Font.DemiBold; Layout.fillWidth: true }
        Controls.Action { context: root; text: "Refresh"; enabled: root.controller.configured && !root.controller.busy; onClicked: root.controller.refresh() }
        Miilo.ToolbarButton { theme: root.theme; kind: "settings"; label: "Intake settings"; onClicked: root.settingsRequested() }
    }
    Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; Layout.fillWidth: true; visible: !root.controller.configured; text: "Connect an intake to receive tasks. You can use your own service or a manual inbox." }
    Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; Layout.fillWidth: true; visible: !!text; text: root.controller.error || root.controller.message }
    Controls.Action { context: root; visible: root.controller.retryArguments.length > 0; enabled: !root.controller.busy; text: "Retry same request"; onClicked: root.controller.retry() }
    ScrollView {
        id: scroll
        Layout.fillWidth: true; Layout.fillHeight: true; contentWidth: availableWidth; clip: true; background: null
        ColumnLayout {
            width: scroll.availableWidth; spacing: root.theme.sectionGap
            Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; visible: root.controller.configured && !root.controller.stale && root.controller.items.length === 0; text: "No incoming tasks" }
            Repeater {
                model: root.controller.items
                delegate: ColumnLayout {
                    id: card
                    required property var modelData
                    readonly property var work: Intake.workContext(modelData)
                    property bool confirmingHandoff: false
                    property bool linking: false
                    Layout.fillWidth: true; spacing: root.theme.gap
                    RowLayout {
                        Layout.fillWidth: true
                        Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; objectName: "intakeTitle"; text: modelData.title; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Miilo.TypeText { typography: root.theme.typography; role: "small"; color: root.theme.accent; text: Intake.label(modelData) }
                    }
                    Miilo.TypeText { typography: root.theme.typography; role: "small"; color: root.theme.foreground; text: Intake.reference(modelData); Layout.fillWidth: true }
                    Miilo.TypeText { typography: root.theme.typography; role: "small"; color: root.theme.foreground; objectName: "intakeOwnership"; visible: card.work !== null; text: card.work ? "Owner: " + ({manual:"You",factory:"Factory",unclaimed:"Unclaimed"}[card.work.owner]) + (card.work.sourceStatus ? "  |  Status: " + card.work.sourceStatus : "") : ""; Layout.fillWidth: true; wrapMode: Text.Wrap }
                    Miilo.TypeText { typography: root.theme.typography; role: "small"; color: root.theme.foreground; visible: card.work !== null && card.work.linksStatus === "unavailable"; text: "Linked work could not be checked. Activity is unknown."; Layout.fillWidth: true; wrapMode: Text.Wrap }
                    Repeater {
                        model: card.work ? card.work.links : []
                        delegate: Controls.Action {
                            required property var modelData
                            context: root
                            text: (modelData.kind === "pull_request" ? "Pull request" : "Branch") + (modelData.provenance === "owner_confirmed" ? " (confirmed by you)" : " (linked in source)")
                            onClicked: if (Intake.safeLink(modelData.url) && !Qt.openUrlExternally(modelData.url)) root.controller.error = "Could not open the work reference."
                        }
                    }
                    Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; text: modelData.summary; Layout.fillWidth: true; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
                    RowLayout {
                        Controls.Action { context: root; text: "Open"; visible: Intake.safeLink(modelData.nativeUrl); onClicked: if (!Qt.openUrlExternally(modelData.nativeUrl)) root.controller.error = "Could not open the link." }
                        Controls.Action { objectName: "intakeAccept"; context: root; text: "Accept"; visible: !!Intake.advertised(card.modelData, "accept") && !Intake.available(card.modelData, "handoff"); enabled: Intake.available(card.modelData, "accept") && !root.controller.busy && !root.controller.stale; onClicked: root.controller.decide(card.modelData, "accept") }
                        Controls.Action { objectName: "intakeHandoff"; context: root; text: "Hand to Factory"; visible: Intake.available(card.modelData, "handoff"); enabled: !root.controller.busy && !root.controller.stale; onClicked: card.confirmingHandoff = !card.confirmingHandoff }
                        Controls.Action { objectName: "intakeDefer"; context: root; text: "Later (4h)"; visible: Intake.available(modelData, "defer"); enabled: !root.controller.busy && !root.controller.stale; onClicked: root.controller.decide(modelData, "defer") }
                        Controls.Action { objectName: "intakeDismiss"; context: root; text: "Dismiss"; visible: Intake.available(modelData, "dismiss"); enabled: !root.controller.busy && !root.controller.stale; onClicked: root.controller.decide(modelData, "dismiss") }
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: root.theme.gap
                        Controls.Action { objectName: "intakeHandle"; context: root; text: card.work && card.work.owner === "manual" ? "Link work" : "I’m handling this"; visible: Intake.available(card.modelData, "handle"); enabled: !root.controller.busy && !root.controller.stale; onClicked: { if (card.work && card.work.owner === "manual") card.linking = !card.linking; else root.controller.decide(card.modelData, "handle"); } }
                        Controls.Action { objectName: "intakeRelease"; context: root; text: "Release ownership"; visible: Intake.available(card.modelData, "release"); enabled: !root.controller.busy && !root.controller.stale; onClicked: root.controller.decide(card.modelData, "release") }
                    }
                    RowLayout {
                        visible: card.linking && Intake.available(card.modelData, "handle")
                        Layout.fillWidth: true
                        Controls.Field { id: workUrl; context: root; placeholderText: "HTTPS branch or PR URL" }
                        Controls.Action { context: root; text: "Confirm link"; enabled: Intake.safeLink(workUrl.text.trim()) && !root.controller.busy && !root.controller.stale; onClicked: { root.controller.decide(card.modelData, "handle", "manual", workUrl.text.trim()); card.linking = false; } }
                    }
                    Miilo.TypeText { typography: root.theme.typography; role: "small"; color: root.theme.foreground; text: Intake.acceptReason(card.modelData); visible: !!text && !Intake.available(card.modelData, "handoff") && !(card.work && card.work.owner === "factory"); Layout.fillWidth: true; wrapMode: Text.Wrap }
                    ColumnLayout {
                        visible: card.confirmingHandoff && Intake.available(card.modelData, "handoff")
                        Layout.fillWidth: true
                        Miilo.TypeText { typography: root.theme.typography; color: root.theme.foreground; text: "Work may already be in flight. Stop or coordinate your existing work before handing this ticket to Factory."; Layout.fillWidth: true; wrapMode: Text.Wrap }
                        RowLayout {
                            Controls.Action { objectName: "intakeConfirmHandoff"; context: root; text: "Confirm handoff"; enabled: !root.controller.busy && !root.controller.stale; onClicked: { root.controller.decide(card.modelData, "handoff"); card.confirmingHandoff = false; } }
                            Controls.Action { context: root; text: "Cancel"; onClicked: card.confirmingHandoff = false }
                        }
                    }
                }
            }
        }
    }
}
