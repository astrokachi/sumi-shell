import QtQuick
import qs.Commons
import "Motion.js" as Motion
import "."

// The resting capsule: the time, alone, on one line. It is the shape every
// other form grows out of, so it stays quiet — no week, no glyphs, no second
// row. The week and the destinations live in MenuForm, which is the same
// capsule widened on hover.
Item {
  id: form

  required property var island

  // Driven by the surface so the form can fade without unmapping.
  property bool shown: true

  readonly property color ink: "#ffffff"

  property date now: new Date()

  Timer {
    interval: 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: form.now = new Date()
  }

  // A fixed slot for the clock, so the capsule doesn't re-spring every time
  // a digit changes width.
  TextMetrics {
    id: clockMetrics
    font: clock.font
    text: "00:00"
  }

  Text {
    id: clock

    // Centred both ways. The width stays the glyphs' own box: padding it
    // would only shift the glyphs off-centre, since the surface already
    // derives the pill's width from idleWidth.
    anchors.horizontalCenter: parent.horizontalCenter
    y: 0
    width: Math.ceil(clockMetrics.width)
    height: Motion.idleHeight
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    text: Qt.formatTime(form.now, "HH:mm")
    color: form.ink
    font.family: Motion.fontUi
    font.pixelSize: Motion.fontSize
    font.weight: Font.DemiBold
    font.letterSpacing: Motion.clockTracking
    renderType: Text.NativeRendering
  }
}
