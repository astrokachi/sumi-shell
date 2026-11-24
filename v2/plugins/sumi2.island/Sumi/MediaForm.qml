import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Motion.js" as Motion
import "."

// The player, as a shape: the art, what is playing, and the three controls
// you actually reach for. It is the same capsule as the clock, so opening it
// from the menu reads as the shape growing rather than a card arriving.
Item {
  id: form

  required property var island
  required property var system
  property bool shown: false

  readonly property color ink: "#ffffff"
  readonly property color accent: Commons.Color.accent
  readonly property var player: system.player
  readonly property bool playing: system.playing
  readonly property real progress: {
    if (!player || !player.length || player.length <= 0) return 0
    return Math.max(0, Math.min(1, player.position / player.length))
  }

  function clock(seconds) {
    var total = Math.max(0, Math.floor(Number(seconds) || 0))
    var minutes = Math.floor(total / 60)
    var rest = total % 60
    return minutes + ":" + (rest < 10 ? "0" : "") + rest
  }

  // ---- art ----------------------------------------------------------------

  Rectangle {
    id: art

    x: 18
    y: 18
    width: 96
    height: 96
    radius: 14
    color: Qt.rgba(1, 1, 1, 0.08)
    clip: true

    Image {
      anchors.fill: parent
      source: form.player && form.player.trackArtUrl ? form.player.trackArtUrl : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      visible: status === Image.Ready
    }

    Text {
      anchors.centerIn: parent
      visible: !form.player || !form.player.trackArtUrl
      text: Motion.glyph.music
      color: Qt.rgba(1, 1, 1, 0.4)
      font.family: Motion.fontIcon
      font.pixelSize: 26
      renderType: Text.NativeRendering
    }
  }

  // ---- what is playing ----------------------------------------------------

  Text {
    id: title

    anchors.left: art.right
    anchors.leftMargin: 16
    anchors.right: parent.right
    anchors.rightMargin: 18
    y: 24
    text: form.player ? (form.player.trackTitle || "Nothing playing") : "Nothing playing"
    color: form.ink
    font.family: Motion.fontUi
    font.pixelSize: 14
    font.weight: Font.DemiBold
    elide: Text.ElideRight
    renderType: Text.NativeRendering
  }

  Text {
    anchors.left: title.left
    anchors.right: title.right
    anchors.top: title.bottom
    anchors.topMargin: 4
    text: form.player ? (form.player.trackArtist || form.player.identity || "") : ""
    color: Qt.rgba(1, 1, 1, 0.5)
    font.family: Motion.fontUi
    font.pixelSize: 11
    elide: Text.ElideRight
    renderType: Text.NativeRendering
  }

  // ---- controls -----------------------------------------------------------

  Row {
    anchors.left: title.left
    y: 78
    spacing: 14

    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: Motion.glyph.previous
      color: Qt.rgba(1, 1, 1, 0.7)
      font.family: Motion.fontIcon
      font.pixelSize: 14
      renderType: Text.NativeRendering

      MouseArea {
        anchors.fill: parent
        anchors.margins: -8
        onClicked: if (form.player) form.player.previous()
      }
    }

    Rectangle {
      width: 34
      height: 34
      radius: 17
      color: Qt.rgba(1, 1, 1, 0.12)

      Text {
        anchors.centerIn: parent
        text: form.playing ? Motion.glyph.pause : Motion.glyph.play
        color: form.ink
        font.family: Motion.fontIcon
        font.pixelSize: 12
        renderType: Text.NativeRendering
      }

      MouseArea {
        anchors.fill: parent
        onClicked: if (form.player) form.player.togglePlaying()
      }
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: Motion.glyph.next
      color: Qt.rgba(1, 1, 1, 0.7)
      font.family: Motion.fontIcon
      font.pixelSize: 14
      renderType: Text.NativeRendering

      MouseArea {
        anchors.fill: parent
        anchors.margins: -8
        onClicked: if (form.player) form.player.next()
      }
    }
  }

  // ---- progress -----------------------------------------------------------

  Rectangle {
    id: track

    anchors.left: parent.left
    anchors.leftMargin: 18
    anchors.right: parent.right
    anchors.rightMargin: 18
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 20
    height: 4
    radius: 2
    color: Qt.rgba(1, 1, 1, 0.12)

    Rectangle {
      width: Math.max(4, track.width * form.progress)
      height: parent.height
      radius: 2
      color: form.accent
    }
  }

  Text {
    anchors.right: track.right
    anchors.bottom: track.top
    anchors.bottomMargin: 6
    text: form.player ? form.clock(form.player.position) + " / " + form.clock(form.player.length) : ""
    color: Qt.rgba(1, 1, 1, 0.34)
    font.family: Motion.fontUi
    font.pixelSize: 10
    renderType: Text.NativeRendering
  }
}
