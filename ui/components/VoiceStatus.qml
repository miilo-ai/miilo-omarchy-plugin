import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    required property var theme
    property var voice: null
    property bool compact: false
    property bool configured: false
    property string outputPhase: ""
    readonly property string phase: !voice || !voice.armed ? "off" : voice.muted ? "muted" : outputPhase || voice.phase
    readonly property string label: phase==="off" ? (voice && voice.error ? "Voice unavailable" : "Voice off") : phase==="muted" ? "Muted" : phase==="waiting" ? "Wake listening" : phase==="listening" ? "Listening" : phase==="transcribing" ? "Transcribing" : phase==="speaking" ? "Speaking" : phase==="preparing_playback" ? "Preparing reply" : phase==="paused" ? "Replying" : "Starting voice"
    readonly property bool responding: ["transcribing", "paused", "preparing_playback", "speaking"].indexOf(phase) >= 0
    readonly property bool listening: phase === "waiting" || phase === "listening"
    readonly property real inputPulse: listening && voice ? Math.min(1, Math.sqrt(Math.max(0, voice.level)) * 3) : 0
    signal startRequested()
    spacing: theme.gap
    ToolbarButton {
        objectName: "mainVoiceStatus"
        theme: root.theme; circular:true
        kind: "voice"
        label: "Ask Miilo · " + root.label
background: Rectangle {
    objectName: "voiceFaceOutline"
    radius: width / 2; color: "transparent"
    border.width: root.phase !== "off" || parent.activeFocus ? 1 : 0
    border.color: root.responding ? root.theme.accent : root.theme.foreground
    opacity: root.listening ? 0.35 + root.inputPulse * 0.65 : 1
    Behavior on opacity { NumberAnimation { duration: root.theme.duration(90) } }
}
contentItem: MiiloSymbol {
    ink: root.responding ? root.theme.accent : root.configured ? root.theme.foreground : root.theme.widget.ink("muted")
    scale: root.theme.reduceMotion ? 1 : 1 + root.inputPulse * 0.08
    Behavior on scale { NumberAnimation { duration: root.theme.duration(90) } }
}
        onClicked: root.startRequested()
    }
    TypeText { visible:!root.compact && root.phase!=="off"; typography: root.theme.typography; role:"small"; text:root.label; color:root.theme.foreground; wrapMode:Text.NoWrap }
}
