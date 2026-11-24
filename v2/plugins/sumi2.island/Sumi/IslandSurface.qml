import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import "Motion.js" as Motion
import "."

// One screen's island.
//
// Two surfaces: a spacer that holds the bar's reserved height, and the canvas
// the island is drawn on. The canvas is tall enough for the biggest form and
// ignores exclusion — what it hands to the window manager is a mask over the
// one capsule, so clicks land on the island and fall through everywhere else.
//
// The capsule itself is two springs — width and height — fed by the size of
// the form being shown. Everything else here exists to make the transition
// between two forms read as one shape changing rather than one shape leaving
// and another arriving.
Item {
  id: surface

  required property var modelData
  required property var island
  required property var system

  readonly property var targetScreen: modelData

  // Fullscreen is per screen: the monitor's own active workspace decides.
  readonly property var monitor: Hyprland.monitorFor(targetScreen)
  readonly property var workspace: monitor ? monitor.activeWorkspace : null
  readonly property bool fullscreen: !!workspace && !!workspace.lastIpcObject && workspace.lastIpcObject.hasfullscreen === true

  readonly property bool expanded: island.open || island.shownForm === "osd"

  // ---- the size of each form ----------------------------------------------

  readonly property int launchRows: Math.max(1, Math.min(Motion.maxRows, island.results.length))

  function formWidth(name) {
    switch (name) {
    case "osd": return Motion.osdWidth
    case "menu": return menuForm.expanded ? Motion.panelWidth : Motion.menuWidth
    case "launch": return Motion.launchWidth
    case "clipboard": return Motion.launchWidth
    case "command": return Motion.launchWidth
    case "control": return Motion.controlWidth
    case "media": return Motion.mediaWidth
    case "power": return Motion.powerWidth
    case "theme": return Motion.themeWidth
    default: return Motion.idleWidth
    }
  }

  // A list form is the search band, a hairline, the rows, and one small
  // bottom pad. Sized exactly so the card never ends in dead black.
  function listHeight(rows) {
    var n = Math.max(1, rows)
    return Motion.launchHeader + 1 + 8 + n * Motion.rowHeight + (n - 1) * Motion.rowGap + 10
  }

  // Theme rows are shorter than the launcher's and the first of them is twice
  // as tall, so the card needs its own measure rather than listHeight().
  function themeListHeight(rows) {
    var n = Math.max(1, rows)
    return Motion.themeHeader + 1 + Motion.themeRuleGap + n * Motion.themeRowHeight + 10
      + (n > 1 ? Motion.themeRowHeight + (n - 1) * Motion.themeRowGap : 0)
  }

  function formHeight(name) {
    switch (name) {
    case "osd": return Motion.osdHeight
    case "menu": return menuForm.expanded ? Motion.panelHeight : Motion.menuHeight
    case "launch": return surface.listHeight(launchRows)
    case "clipboard": return surface.listHeight(Math.min(Motion.maxRows, clipForm.rowCount))
    case "command": return surface.listHeight(Math.min(Motion.maxRows, commandForm.rowCount))
    case "control": return Motion.controlHeight + Motion.idleHeight
    case "media": return Motion.mediaHeight + Motion.idleHeight
    case "power": return Motion.powerHeight + Motion.idleHeight
    // The theme switch is a card, not a taller pill: its list hangs under the
    // band the clock keeps, so the band's height is part of the shape.
    case "theme": return surface.themeListHeight(themeForm.rowCount) + Motion.idleHeight
    default: return Motion.idleHeight
    }
  }

  // ---- the shape's springs -------------------------------------------------

  Spring {
    id: shapeWidth
    target: surface.formWidth(island.shownForm)
    response: island.shownForm === "menu" && menuForm.expanded ? Motion.expandResponse : island.shownForm === "menu" ? Motion.hoverResponse : surface.expanded ? Motion.expandResponse : Motion.collapseResponse
    bounce: island.shownForm === "menu" && menuForm.expanded ? Motion.arriveBounce : island.shownForm === "menu" ? 0 : surface.expanded ? Motion.arriveBounce : Motion.departBounce
    animated: Style.duration(1) > 0
  }

  Spring {
    id: shapeHeight
    target: surface.formHeight(island.shownForm)
    response: island.shownForm === "menu" && menuForm.expanded ? Motion.expandResponse : island.shownForm === "menu" ? Motion.hoverResponse : surface.expanded ? Motion.expandResponse : Motion.collapseResponse
    bounce: island.shownForm === "menu" && menuForm.expanded ? Motion.arriveBounce : island.shownForm === "menu" ? 0 : surface.expanded ? Motion.arriveBounce : Motion.departBounce
    animated: Style.duration(1) > 0
  }

  // ---- pointer ------------------------------------------------------------

  property string pendingForm: ""

  Timer {
    id: glyphTimer
    interval: Motion.intentDelay
    onTriggered: {
      var next = surface.pendingForm
      surface.pendingForm = ""
      if (next && surface.island.shownForm === "menu") surface.island.morphTo(next)
    }
  }

  Timer {
    id: leaveTimer
    interval: Motion.leaveDelay
    onTriggered: surface.island.morphHome()
  }

  Timer {
    id: holdTimer
    interval: Motion.splitHold
    onTriggered: {
      if (!groupHover.hovered) return
      capsuleMouse.held = true
      surface.island.toggleSplit()
    }
  }

  // A glyph is under the pointer. Commit after a short rest, and let a sweep
  // to the next glyph retarget the same timer instead of firing each form.
  function wantForm(name) {
    if (island.shownForm !== "menu" || island.pinned) return
    leaveTimer.stop()
    pendingForm = name
    glyphTimer.restart()
  }

  function cancelGlyph(name) {
    if (island.shownForm !== "menu") return
    if (pendingForm !== name) return
    glyphTimer.stop()
    pendingForm = ""
  }

  function cancelWant() {
    glyphTimer.stop()
    pendingForm = ""
    leaveTimer.restart()
  }

  // ---- surfaces ------------------------------------------------------------

  // Reserves the island's resting height, draws nothing, takes no input. In
  // fullscreen it disappears entirely, so the focused window is edge to edge.
  PanelWindow {
    id: spacer

    screen: surface.targetScreen
    visible: !surface.fullscreen
    color: "transparent"
    anchors { top: true; left: true; right: true }
    implicitHeight: surface.fullscreen ? 0 : Motion.topMargin + Motion.idleHeight + Motion.shadowRoom
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.namespace: "sumi2-island"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region {}
  }

  // The island itself. Tall enough for the control centre, ignores exclusion,
  // and hands the compositor a mask over the one capsule.
  PanelWindow {
    id: canvas

    screen: surface.targetScreen
    visible: true
    color: "transparent"
    anchors { top: true; left: true; right: true }
    implicitHeight: Motion.topMargin + Motion.controlHeight + Motion.formPad
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "sumi2-island"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region { item: group }
    WlrLayershell.keyboardFocus: island.wantsKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // ---- the group ---------------------------------------------------------

    Item {
      id: stage
      anchors.fill: parent

      Item {
        id: group

        x: Math.round((stage.width - width) / 2)
        // The hide is a separate translation and fade, so it never touches the
        // width or height springs and cannot fight a morph in progress.
        y: surface.fullscreen
          ? -(Motion.controlHeight + Motion.topMargin + Motion.formPad)
          : Motion.topMargin
        width: shapeWidth.value
        height: shapeHeight.value
        opacity: surface.fullscreen ? 0 : 1

        Behavior on y {
          NumberAnimation {
            duration: surface.fullscreen ? Motion.hideOut : Motion.hideIn
            easing.type: Easing.InOutCubic
          }
        }
        Behavior on opacity {
          NumberAnimation {
            duration: surface.fullscreen ? Motion.hideOut : Motion.hideIn
            easing.type: Easing.OutCubic
          }
        }

        HoverHandler {
          id: groupHover
          onHoveredChanged: {
            if (hovered) {
              leaveTimer.stop()
              glyphTimer.stop()
              surface.pendingForm = ""
              // No hover delay on the resting capsule: the menu starts now.
              if (surface.island.shownForm === "idle") surface.island.morphTo("menu")
            } else {
              surface.cancelWant()
            }
          }
        }

        // ---- the capsule ----------------------------------------------------

        Item {
          id: shapeHost
          x: 0
          y: 0
          width: parent.width
          height: parent.height

          // The hover menu and the card it expands into are one step softer than
          // the list cards, which is what makes the pill read as a capsule
          // still growing.
          readonly property real radius: Math.min(
            island.shownForm === "menu" ? Motion.menuRadius : Motion.corner(height),
            width / 2)

          Shadow {
            anchors.fill: parent
            radius: shapeHost.radius
            visible: shapeHost.height > 2
          }

          Item {
            id: shape
            anchors.fill: parent
            clip: true

            Rectangle {
              anchors.fill: parent
              radius: shapeHost.radius
              color: Motion.surface
            }


            // The whole sleeping capsule is the click target: a click opens
            // the launcher, a deliberate hold splits the menu open. It sits
            // under the forms, so glyph and form controls still win the event.
            MouseArea {
              id: capsuleMouse
              anchors.fill: parent
              enabled: island.shownForm === "idle" || island.shownForm === "menu"
              acceptedButtons: Qt.LeftButton
              property bool held: false

              onPressed: {
                held = false
                holdTimer.restart()
              }
              onReleased: {
                holdTimer.stop()
                if (held) {
                  island.releaseSplit()
                  if (!groupHover.hovered) leaveTimer.restart()
                }
              }
              onCanceled: {
                holdTimer.stop()
                if (held) island.releaseSplit()
              }
              onClicked: if (!held) island.toggleForm("launch")
            }

            // Every form lives here at once and fades; the shape never swaps
            // children mid-flight, which is what keeps the morph continuous.
            IdleForm {
              id: idleForm
              island: surface.island
              anchors.fill: parent
              shown: island.shownForm === "idle"
              opacity: shown ? 1 : 0
              visible: opacity > 0
              Behavior on opacity {
                SequentialAnimation {
                  PauseAnimation { duration: idleForm.shown ? Motion.contentLead : 0 }
                  NumberAnimation { duration: idleForm.shown ? Motion.contentIn : Motion.contentOut; easing.type: Easing.OutCubic }
                }
              }
            }

            MenuForm {
              id: menuForm
              island: surface.island
              system: surface.system
              anchors.fill: parent
              shown: island.shownForm === "menu"
              opacity: shown ? 1 : 0
              visible: opacity > 0
              Behavior on opacity {
                SequentialAnimation {
                  PauseAnimation { duration: menuForm.shown ? Motion.contentLead : 0 }
                  NumberAnimation { duration: menuForm.shown ? Motion.contentIn : Motion.contentOut; easing.type: Easing.OutCubic }
                }
              }
              onGlyphHovered: function(name) { surface.wantForm(name) }
              onGlyphUnhovered: function(name) { surface.cancelGlyph(name) }
              onGlyphActivated: function(name) { surface.island.toggleForm(name) }
            }

            LaunchForm {
              id: launchForm
              island: surface.island
              anchors.fill: parent
              mode: "launch"
              shown: island.shownForm === "launch"
              opacity: shown ? 1 : 0
              visible: opacity > 0
              Behavior on opacity {
                SequentialAnimation {
                  PauseAnimation { duration: launchForm.shown ? Motion.contentLead : 0 }
                  NumberAnimation { duration: launchForm.shown ? Motion.contentIn : Motion.contentOut; easing.type: Easing.OutCubic }
                }
              }
            }

            ClipboardForm {
              id: clipForm
              island: surface.island
              anchors.fill: parent
              shown: island.shownForm === "clipboard"
              opacity: shown ? 1 : 0
              visible: opacity > 0
              Behavior on opacity {
                SequentialAnimation {
                  PauseAnimation { duration: clipForm.shown ? Motion.contentLead : 0 }
                  NumberAnimation { duration: clipForm.shown ? Motion.contentIn : Motion.contentOut; easing.type: Easing.OutCubic }
                }
              }
            }

            // The command centre: Omarchy's menu tree in the island's own
            // drawing. Same mount pattern as the clipboard above.
            CommandForm {
              id: commandForm
              island: surface.island
              anchors.fill: parent
              shown: island.shownForm === "command"
              opacity: shown ? 1 : 0
              visible: opacity > 0
              Behavior on opacity {
                SequentialAnimation {
                  PauseAnimation { duration: commandForm.shown ? Motion.contentLead : 0 }
                  NumberAnimation { duration: commandForm.shown ? Motion.contentIn : Motion.contentOut; easing.type: Easing.OutCubic }
                }
              }
            }

            ControlForm {
              id: controlForm
              island: surface.island
              system: surface.system
              anchors.fill: parent
              // The card starts below the pill, not over it.
              anchors.topMargin: Motion.idleHeight
              shown: island.shownForm === "control"
              opacity: shown ? 1 : 0
              visible: opacity > 0
              Behavior on opacity {
                SequentialAnimation {
                  PauseAnimation { duration: controlForm.shown ? Motion.contentLead : 0 }
                  NumberAnimation { duration: controlForm.shown ? Motion.contentIn : Motion.contentOut; easing.type: Easing.OutCubic }
                }
              }
            }

            MediaForm {
              id: mediaForm
              island: surface.island
              system: surface.system
              anchors.fill: parent
              // The card starts below the pill, not over it.
              anchors.topMargin: Motion.idleHeight
              shown: island.shownForm === "media"
              opacity: shown ? 1 : 0
              visible: opacity > 0
              Behavior on opacity {
                SequentialAnimation {
                  PauseAnimation { duration: mediaForm.shown ? Motion.contentLead : 0 }
                  NumberAnimation { duration: mediaForm.shown ? Motion.contentIn : Motion.contentOut; easing.type: Easing.OutCubic }
                }
              }
            }

            PowerForm {
              id: powerForm
              island: surface.island
              anchors.fill: parent
              // The card starts below the pill, not over it.
              anchors.topMargin: Motion.idleHeight
              shown: island.shownForm === "power"
              opacity: shown ? 1 : 0
              visible: opacity > 0
              Behavior on opacity {
                SequentialAnimation {
                  PauseAnimation { duration: powerForm.shown ? Motion.contentLead : 0 }
                  NumberAnimation { duration: powerForm.shown ? Motion.contentIn : Motion.contentOut; easing.type: Easing.OutCubic }
                }
              }
            }

            ThemeForm {
              id: themeForm
              island: surface.island
              anchors.fill: parent
              // The card starts below the pill, not over it.
              anchors.topMargin: Motion.idleHeight
              shown: island.shownForm === "theme"
              opacity: shown ? 1 : 0
              visible: opacity > 0
              Behavior on opacity {
                SequentialAnimation {
                  PauseAnimation { duration: themeForm.shown ? Motion.contentLead : 0 }
                  NumberAnimation { duration: themeForm.shown ? Motion.contentIn : Motion.contentOut; easing.type: Easing.OutCubic }
                }
              }
            }

            // The pill does not disappear when a card drops out of it. The
            // clock keeps its seat, and the card's content starts on the far
            // side of one hairline — which is what makes a panel read as
            // hanging from the pill rather than as having replaced it.
            Item {
              id: pillBand

              anchors.top: parent.top
              anchors.left: parent.left
              anchors.right: parent.right
              height: Motion.idleHeight
              visible: opacity > 0
              // The menu fades out over this exact band as it grows in. Drawn
              // above it, the band keeps the clock still through the hover;
              // any form the menu hands off to hides the band in the same
              // frame, so the menu's own content is never covered.
              z: island.shownForm === "menu" ? 2 : 0
              opacity: island.shownForm === "control"
                || island.shownForm === "media"
                || island.shownForm === "power"
                || island.shownForm === "theme"
                || island.shownForm === "menu" ? 1 : 0
              Behavior on opacity { NumberAnimation { duration: Motion.fadeIn } }

              property date now: new Date()

              Timer {
                interval: 1000
                running: pillBand.visible
                repeat: true
                triggeredOnStart: true
                onTriggered: pillBand.now = new Date()
              }

              TextMetrics {
                id: bandClockMetrics
                font.family: Motion.fontUi
                font.pixelSize: Motion.fontSize
                font.weight: Font.DemiBold
                font.letterSpacing: Motion.clockTracking
                text: "00:00"
              }

              Text {
                anchors.left: parent.left
                anchors.leftMargin: Motion.formPad + 2
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatTime(pillBand.now, "HH:mm")
                color: "#ffffff"
                font.family: Motion.fontUi
                font.pixelSize: Motion.fontSize
                font.weight: Font.DemiBold
                font.letterSpacing: Motion.clockTracking
                // Same ink, same slot as the resting clock: the left pad, the
                // fixed clock box and the centring all mirror IdleForm so the
                // hover cannot nudge the time by a pixel.
                width: Math.ceil(bandClockMetrics.width)
                horizontalAlignment: Text.AlignHCenter
                renderType: Text.NativeRendering
              }

              Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Qt.rgba(1, 1, 1, Motion.hairline)
              }
            }

            OsdForm {
              id: osdForm
              island: surface.island
              anchors.fill: parent
              shown: island.shownForm === "osd"
              opacity: shown ? 1 : 0
              visible: opacity > 0
            }
          }
        }
      }
    }
  }
}
