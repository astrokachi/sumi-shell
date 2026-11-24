import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Motion.js" as Motion
import "."

// The control centre, as a shape the capsule grows into: two big tiles for
// the radios, four small ones for the things you flick, two sliders, and a
// row of doors to the other forms. Everything here is a live reading, so the
// capsule is worth opening even when you change nothing.
Item {
  id: form

  required property var island
  required property var system
  property bool shown: false

  readonly property color ink: "#ffffff"
  readonly property color accent: Commons.Color.accent
  readonly property real pad: Motion.controlPad
  readonly property real inner: width - pad * 2
  readonly property real halfTile: (inner - 12) / 2
  readonly property real quarterTile: (inner - 36) / 4
  readonly property real chip: (inner - 24) / 3

  readonly property bool dnd: !!island.notifications && island.notifications.doNotDisturb
  readonly property bool nightlight: !!island.nightlight && island.nightlight.enabled

  // ---- tiles --------------------------------------------------------------

  component Tile: Rectangle {
    id: tile

    property string glyph: ""
    property string title: ""
    property string note: ""
    property bool on: false
    signal toggled()

    radius: 16
    // On is not another colour, it is more light: the tile lifts a step and
    // its glyph comes up to full white. Flooding tiles with the accent
    // coloured the panel instead of reading the state.
    color: tile.on ? "#1e1e1e" : Motion.raisedQuiet
    Behavior on color { ColorAnimation { duration: Motion.fadeIn } }

    Text {
      id: tileGlyph
      anchors.left: parent.left
      anchors.leftMargin: 14
      anchors.top: parent.top
      anchors.topMargin: 14
      text: tile.glyph
      color: tile.on ? "#ffffff" : Qt.rgba(1, 1, 1, 0.40)
      Behavior on color { ColorAnimation { duration: Motion.fadeIn } }
      font.family: Motion.fontIcon
      font.pixelSize: 17
      renderType: Text.NativeRendering
    }

    // One sage dot is the panel's whole accent budget.
    Rectangle {
      visible: tile.on
      width: 5
      height: 5
      radius: 2.5
      anchors.right: parent.right
      anchors.rightMargin: 14
      anchors.top: parent.top
      anchors.topMargin: 15
      color: form.accent
    }

    Text {
      anchors.left: tileGlyph.left
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 14
      text: tile.title
      color: tile.on ? form.ink : Qt.rgba(1, 1, 1, 0.62)
      font.family: Motion.fontUi
      font.pixelSize: 13
      font.weight: Font.DemiBold
      renderType: Text.NativeRendering
    }

    Text {
      anchors.right: parent.right
      anchors.rightMargin: 14
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 14
      text: tile.note
      color: Qt.rgba(1, 1, 1, 0.34)
      font.family: Motion.fontUi
      font.pixelSize: 11
      elide: Text.ElideRight
      renderType: Text.NativeRendering
    }

    MouseArea {
      anchors.fill: parent
      onClicked: tile.toggled()
    }
  }

  component Flick: Rectangle {
    id: flick

    property string glyph: ""
    property string note: ""
    property bool on: false
    signal toggled()

    radius: 16
    color: flick.on ? "#1e1e1e" : Motion.raisedQuiet
    Behavior on color { ColorAnimation { duration: Motion.fadeIn } }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: parent.top
      anchors.topMargin: 14
      text: flick.glyph
      color: flick.on ? "#ffffff" : Qt.rgba(1, 1, 1, 0.40)
      Behavior on color { ColorAnimation { duration: Motion.fadeIn } }
      font.family: Motion.fontIcon
      font.pixelSize: 17
      renderType: Text.NativeRendering
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 12
      text: flick.note
      color: Qt.rgba(1, 1, 1, 0.34)
      font.family: Motion.fontUi
      font.pixelSize: 11
      font.weight: Font.Medium
      renderType: Text.NativeRendering
    }

    MouseArea {
      anchors.fill: parent
      onClicked: flick.toggled()
    }
  }

  component Slider: Item {
    id: slider

    property string glyph: ""
    property real value: 0
    property bool muted: false
    signal moved(real value)

    height: 40

    Text {
      id: sliderGlyph
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      text: slider.glyph
      color: Qt.rgba(1, 1, 1, 0.55)
      font.family: Motion.fontIcon
      font.pixelSize: 14
      renderType: Text.NativeRendering
    }

    Rectangle {
      id: track
      anchors.left: sliderGlyph.right
      anchors.leftMargin: 14
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
    height: 3
    radius: 1.5
    color: Qt.rgba(1, 1, 1, 0.12)

    Rectangle {
      id: fill
      width: Math.max(3, track.width * Math.max(0, Math.min(1, slider.value)))
      height: parent.height
      radius: 1.5
      color: slider.muted ? Qt.rgba(1, 1, 1, 0.30) : form.accent
      Behavior on width { NumberAnimation { duration: Motion.fadeIn; easing.type: Easing.OutCubic } }
    }

    // A dot rather than a fatter bar or a handle: thin track, one round
    // marker, which is all the reference gives a slider.
    Rectangle {
      width: 9
      height: 9
      radius: 4.5
      x: fill.width - width / 2
      anchors.verticalCenter: parent.verticalCenter
      color: "#ffffff"
    }

      MouseArea {
        anchors.fill: parent
        anchors.topMargin: -12
        anchors.bottomMargin: -12
        onPressed: function(mouse) { slider.moved(Math.max(0, Math.min(1, mouse.x / track.width))) }
        onPositionChanged: function(mouse) { if (pressed) slider.moved(Math.max(0, Math.min(1, mouse.x / track.width))) }
      }
    }
  }

  component Chip: Rectangle {
    id: chip

    property string glyph: ""
    property string label: ""
    signal activated()

    radius: 12
    color: chipHover.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.07)
    Behavior on color { ColorAnimation { duration: Motion.fadeIn } }

    Text {
      id: chipGlyph
      anchors.left: parent.left
      anchors.leftMargin: 14
      anchors.verticalCenter: parent.verticalCenter
      text: chip.glyph
      color: Qt.rgba(1, 1, 1, 0.8)
      font.family: Motion.fontIcon
      font.pixelSize: 13
      renderType: Text.NativeRendering
    }

    Text {
      anchors.left: chipGlyph.right
      anchors.leftMargin: 10
      anchors.verticalCenter: parent.verticalCenter
      text: chip.label
      color: form.ink
      font.family: Motion.fontUi
      font.pixelSize: 12
      font.weight: Font.Medium
      renderType: Text.NativeRendering
    }

    HoverHandler { id: chipHover }

    MouseArea {
      anchors.fill: parent
      onClicked: chip.activated()
    }
  }

  // ---- layout -------------------------------------------------------------

  Column {
    anchors.fill: parent
    anchors.margins: form.pad
    spacing: 12

    Row {
      spacing: 12

      Tile {
        width: form.halfTile
        height: 84
        glyph: Motion.glyph.wifi
        title: "Wi-Fi"
        note: form.system.wifiConnected ? form.system.ssid : form.system.wifiOn ? "Not connected" : "Off"
        on: form.system.wifiOn
        onToggled: form.system.setWifi(!form.system.wifiOn)
      }

      Tile {
        width: form.halfTile
        height: 84
        glyph: Motion.glyph.bluetooth
        title: "Bluetooth"
        note: form.system.bluetoothOn ? (form.system.bluetoothDevice || "On") : "Off"
        on: form.system.bluetoothOn
        onToggled: form.system.setBluetooth(!form.system.bluetoothOn)
      }
    }

    Row {
      spacing: 12

      Flick {
        width: form.quarterTile
        height: 70
        glyph: form.system.muted ? Motion.glyph.volumeMute : Motion.glyph.volume
        note: Math.round(form.system.volume * 100) + "%"
        on: form.system.volume > 0.001 && !form.system.muted
        onToggled: form.system.setVolume(form.system.volume > 0.001 ? 0 : 0.5)
      }

      Flick {
        width: form.quarterTile
        height: 70
        glyph: Motion.glyph.sun
        note: Math.round(form.system.brightness * 100) + "%"
        on: form.system.brightness > 0.02
        onToggled: form.system.setBrightness(form.system.brightness > 0.5 ? 0.2 : 1)
      }

      Flick {
        width: form.quarterTile
        height: 70
        glyph: Motion.glyph.bell
        note: "Quiet"
        on: form.dnd
        onToggled: if (form.island.notifications) form.island.notifications.setDoNotDisturb(!form.dnd)
      }

      Flick {
        width: form.quarterTile
        height: 70
        glyph: Motion.glyph.moon
        note: "Night"
        on: form.nightlight
        onToggled: if (form.island.nightlight) form.island.nightlight.setNightlight(!form.nightlight)
      }
    }

    Slider {
      width: form.inner
      glyph: form.system.muted ? Motion.glyph.volumeMute : Motion.glyph.volume
      value: form.system.volume
      muted: form.system.muted
      onMoved: function(value) { form.system.setVolume(value) }
    }

    Slider {
      width: form.inner
      glyph: Motion.glyph.sun
      value: form.system.brightness
      onMoved: function(value) { form.system.setBrightness(value) }
    }

    Row {
      spacing: 12

      Chip {
        width: form.chip
        height: 44
        glyph: Motion.glyph.palette
        label: "Theme"
        onActivated: form.island.morphTo("theme")
      }

      Chip {
        width: form.chip
        height: 44
        glyph: Motion.glyph.power
        label: "Power"
        onActivated: form.island.morphTo("power")
      }

      Chip {
        width: form.chip
        height: 44
        glyph: Motion.glyph.lock
        label: "Lock"
        onActivated: { form.island.home(); Util.execDetached("omarchy-system-lock") }
      }
    }
  }
}
