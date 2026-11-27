import QtQuick
import Quickshell.Services.SystemTray
import qs.Commons
import "SumiMotion.js" as SumiMotion

// The way into the tray: a quiet chevron that shows only while some app is
// running in the background (Discord, Steam, 1Password, anything that keeps
// a tray icon after its window closes). It points down at rest and turns up
// while the tray is open. A click opens TrayPanel under it.
Item {
  id: button

  required property var host
  required property string screenName

  readonly property var ds: host.ds
  readonly property color ink: host.foreground
  readonly property bool open: host.trayScreen === screenName
  readonly property int count: {
    var values = SystemTray.items.values
    var n = 0
    for (var i = 0; i < values.length; i++) if (values[i].status !== Status.Passive) n++
    return n
  }
  readonly property bool attention: {
    var values = SystemTray.items.values
    for (var i = 0; i < values.length; i++) if (values[i].status === Status.NeedsAttention) return true
    return false
  }

  visible: count > 0
  implicitWidth: visible ? Style.space(22) : 0
  implicitHeight: host.barSize

  Rectangle {
    anchors.centerIn: parent
    width: Style.space(22)
    height: Style.space(22)
    radius: button.ds.rChip
    color: Qt.rgba(button.ink.r, button.ink.g, button.ink.b, button.open ? 0.14 : hover.hovered ? 0.09 : 0)
    Behavior on color { ColorAnimation { duration: Style.duration(SumiMotion.hoverMs) } }

    SumiIcon {
      anchors.centerIn: parent
      name: "chevron"
      size: 14
      stroke: 1.6
      color: button.open || hover.hovered ? button.ink : button.ds.ink2
      // The chevron path points right; turn it down, and up while open.
      rotation: button.open ? -90 : 90
      Behavior on rotation {
        NumberAnimation { duration: Style.duration(SumiMotion.stateMs); easing.type: Easing.OutCubic }
      }
    }

    // An app asking for attention: a small shu dot, the only colour here.
    Rectangle {
      visible: button.attention && !button.open
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space(3)
      width: 5
      height: 5
      radius: 2.5
      color: button.ds.signal
    }
  }

  HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
  TapHandler { onTapped: button.host.toggleTray(button.screenName) }
}
