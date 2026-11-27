import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "NotchLayout.js" as NotchLayout
import "SumiMotion.js" as SumiMotion

// One screen's bar: the Omarchy menu, workspaces and app name on the left,
// the notch in the middle, status widgets on the right.
PanelWindow {
  id: win

  required property var modelData
  required property var host

  readonly property string screenName: modelData ? String(modelData.name || "") : ""

  screen: modelData
  anchors { top: true; left: true; right: true }
  implicitHeight: host.barSize
  margins.top: host.barHidden ? -host.barSize : 0
  exclusionMode: host.barHidden ? ExclusionMode.Ignore : ExclusionMode.Auto
  color: "transparent"
  surfaceFormat.opaque: false

  // The stock bar's namespace, so Omarchy's glass blur and layer rules apply.
  WlrLayershell.namespace: "omarchy-bar"
  WlrLayershell.layer: WlrLayer.Top

  VideoWakeLock {
    window: win
  }

  BarFacade {
    id: stripFacade
    host: win.host
  }

  // The bar, as in the reference: no strip of its own under a floating pill.
  // A black pill with a clear bar floats over the wallpaper with nothing
  // behind it but a whisper of shadow fading in from the top edge, so the
  // wallpaper still reads as the desktop rather than sitting under a shelf.
  Item {
    anchors.fill: parent
    visible: win.host.transparent

    Rectangle {
      anchors.fill: parent
      gradient: Gradient {
        GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.34) }
        GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.10) }
        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.0) }
      }
    }
  }

  Rectangle {
    anchors.fill: parent
    visible: !win.host.transparent
    color: win.host.glassy ? win.host.glassBackground : win.host.background
    Behavior on color { ColorAnimation { duration: 420; easing.type: Easing.InOutCubic } }

    // A hairline along the bottom edge.
    Rectangle {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      height: 1
      color: Qt.rgba(1, 1, 1, 0.06)
    }
  }

  // As on Omarchy's bar: a double-click on empty bar space steps the
  // background through solid, glassy and clear. Below everything else, so
  // the bar's own controls keep their clicks.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton
    onDoubleClicked: win.host.cycleBackground()
  }

  Row {
    id: leftCluster
    anchors.left: parent.left
    anchors.leftMargin: Style.space(14)
    anchors.verticalCenter: parent.verticalCenter
    height: parent.height
    spacing: Style.space(18)

    // The Omarchy menu, with every one of its stock entries.
    Item {
      id: logo
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: glyph.implicitWidth + Style.space(6)
      implicitHeight: win.host.barSize

      // Sumi's mark: 墨, ink.
      Text {
        id: glyph
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: "墨"
        font.family: win.host.ds.fontJp
        font.pixelSize: 14
        color: win.host.foreground
        opacity: logoHover.hovered ? 0.72 : 1
        Behavior on opacity { NumberAnimation { duration: Style.duration(SumiMotion.hoverMs) } }
      }

      HoverHandler { id: logoHover; cursorShape: Qt.PointingHandCursor }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(mouse) {
          if (mouse.button === Qt.RightButton) win.host.run("xdg-terminal-exec")
          else {
            // Tell the menu where it was opened from, so it unfolds from here.
            var at = logo.mapToItem(null, logo.width / 2, logo.height)
            win.host.run("omarchy-shell shell toggle omarchy.menu '{\"menu\":\"root\",\"from\":{\"x\":"
              + Math.round(at.x) + ",\"y\":" + Math.round(at.y) + "}}'")
          }
        }
      }
    }

    Workspaces {
      anchors.verticalCenter: parent.verticalCenter
      host: win.host
      screen: win.modelData
    }

    AppName {
      anchors.verticalCenter: parent.verticalCenter
      host: win.host
      visible: win.host.showAppName && implicitWidth > 0
      // Leave the notch room to open into.
      width: Math.min(implicitWidth, Math.max(0, win.width / 2 - notch.width / 2 - x - Style.space(40)))
    }

    WidgetRow {
      id: leftRow
      anchors.verticalCenter: parent.verticalCenter
      host: win.host
      facade: stripFacade
      sections: ["left"]
      screenName: win.screenName
      dragWindow: win
    }
  }

  // The middle: Sumi's plain time, always; a click drops Sumi's calendar
  // under it. omarchy.clock's entry in "center" only lends its settings
  // (week start) now; the stock widget isn't built. The notch (its widget
  // wings, live activity and click/customize menu) is gone; Notch.qml is
  // left in place, just unused.
  Item {
    id: notch
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.verticalCenter: parent.verticalCenter
    implicitWidth: plainClock.implicitWidth
    implicitHeight: win.host.barSize
    width: implicitWidth
    height: implicitHeight

    Clock {
      id: plainClock
      anchors.centerIn: parent
      ink: win.host.foreground
      family: win.host.uiFamily
      hour12: !win.host.clock24
      showDate: win.host.showDate
      textBump: win.host.ds.textBump
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: win.host.toggleCalendar(win.screenName)
    }
  }

  Row {
    id: rightCluster
    anchors.right: parent.right
    anchors.rightMargin: Style.space(14)
    anchors.verticalCenter: parent.verticalCenter
    height: parent.height
    spacing: Style.space(14)

    WidgetRow {
      id: rightRow
      anchors.verticalCenter: parent.verticalCenter
      host: win.host
      facade: stripFacade
      sections: ["right"]
      screenName: win.screenName
      fixedEdge: "end"
      dragWindow: win
    }

    // Apps running in the background; hidden while there are none.
    TrayButton {
      id: trayButton
      anchors.verticalCenter: parent.verticalCenter
      host: win.host
      screenName: win.screenName
    }

    StatusCluster {
      id: statusCluster
      anchors.verticalCenter: parent.verticalCenter
      host: win.host
      screenName: win.screenName
    }
  }

  // ---- dragging widgets along the bar --------------------------------------------

  // A widget on the bar can be picked up and put down elsewhere on it: in
  // another place in its group, or in the other group (left of the clock
  // goes to `left`, right of it to `right`). Pulled well below the bar, the
  // drag is called off, and letting go leaves everything as it was.
  property var dragHost: null
  property real dragGrabOffset: 0
  property real dragX: 0
  property bool dragCancelled: false
  property string dropSection: ""
  property int dropIndex: -1
  property real dropMarkX: 0

  function rowHosts(section) {
    var hosts = host.widgetHosts.filter(function(h) {
      return h && h.screenName === win.screenName && !h.inNotch && h.section === section && h.dragWindow === win
    })
    hosts.sort(function(a, b) { return a.entryIndex - b.entryIndex })
    return hosts
  }

  function beginDrag(slot, pressPoint, point) {
    host.hideTooltip(null)
    host.closeMenusExcept("")
    var origin = slot.mapToItem(null, 0, 0)
    dragGrabOffset = pressPoint.x - origin.x
    dragHost = slot
    trackDrag(point)
  }

  function trackDrag(point) {
    if (!dragHost) return
    dragX = point.x
    dragCancelled = point.y > height + Style.space(56)
    if (dragCancelled) { dropSection = ""; return }

    var section = point.x < width / 2 ? "left" : "right"
    var all = rowHosts(section)
    var others = all.filter(function(h) { return h !== dragHost })
    var shown = others.filter(function(h) { return h.width > 0 })
    // The place among the section's entries, counted without the dragged
    // one (NotchLayout.place takes it out before putting it back).
    var index = others.length
    var mark = -1
    for (var i = 0; i < shown.length; i++) {
      var left = shown[i].mapToItem(null, 0, 0).x
      if (point.x < left + shown[i].width / 2) {
        index = others.indexOf(shown[i])
        mark = left
        break
      }
    }
    if (mark < 0) {
      if (shown.length > 0) {
        var last = shown[shown.length - 1]
        mark = last.mapToItem(null, last.width, 0).x
      } else {
        // An empty row takes no room, and a Row leaves an empty child
        // unplaced, so mark the gap the group would open instead: after the
        // app name on the left, before the status glyphs on the right.
        mark = section === "left"
          ? leftCluster.mapToItem(null, leftCluster.width, 0).x + leftCluster.spacing / 2
          : rightCluster.mapToItem(null, 0, 0).x - rightCluster.spacing / 2
      }
    }
    // Put down beside where it already was, among what shows: no move,
    // even when hidden widgets sit around it in the section.
    if (section === dragHost.section) {
      var shownAll = all.filter(function(h) { return h.width > 0 })
      var home = shownAll.indexOf(dragHost)
      var landing = shown.length
      for (var j = 0; j < shown.length; j++) if (others.indexOf(shown[j]) >= index) { landing = j; break }
      if (home === landing) {
        index = dragHost.entryIndex
        var origin = dragHost.mapToItem(null, 0, 0).x
        mark = point.x < origin + dragHost.width / 2 ? origin : origin + dragHost.width
      }
    }
    dropSection = section
    dropIndex = index
    dropMarkX = mark
  }

  function endDrag() {
    var slot = dragHost
    var section = dropSection
    var index = dropIndex
    var cancelled = dragCancelled
    dragHost = null
    dropSection = ""
    dropIndex = -1
    dragCancelled = false
    if (!slot || cancelled || section === "") return

    var id = String(slot.entry && slot.entry.id || "")
    var layout = host.layoutConfig
    var at = NotchLayout.locate(layout, id)
    if (!at) return
    if (at.section === section && at.index === index) return
    var next = NotchLayout.place(layout, host.notchConfig, id, section, index)
    host.saveNotchLayout(next.layout, next.notch)
  }

  // The widget under the pointer: a live copy, so a ticking clock or a
  // counting badge keeps going while it's carried.
  ShaderEffectSource {
    id: ghost
    z: 20
    visible: !!win.dragHost
    sourceItem: win.dragHost
    live: true
    hideSource: false
    width: win.dragHost ? win.dragHost.width : 0
    height: win.dragHost ? win.dragHost.height : 0
    x: Math.round(win.dragX - win.dragGrabOffset)
    y: 0
    opacity: win.dragCancelled ? 0.35 : 0.95
    Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
  }

  // Where it will land: a thin upright rule of ink.
  Rectangle {
    z: 19
    visible: !!win.dragHost && win.dropSection !== ""
    x: Math.round(win.dropMarkX - width / 2)
    anchors.verticalCenter: parent.verticalCenter
    width: 2
    height: Math.round(win.host.barSize * 0.56)
    radius: 1
    color: win.host.foreground
  }

  ControlCenter {
    host: win.host
    bar: win
    screenName: win.screenName
    anchorItem: statusCluster
  }

  CalendarPanel {
    host: win.host
    bar: win
    screenName: win.screenName
    anchorItem: notch
  }

  TrayPanel {
    host: win.host
    bar: win
    screenName: win.screenName
    anchorItem: trayButton
  }

  Control {
    host: win.host
    bar: win
    anchorItem: notch
    screenName: win.screenName
  }

  PopupWindow {
    id: tooltipWindow

    visible: win.host.tooltipShown && win.host.targetBelongsToWindow(win.host.tooltipTarget, win)
    color: "transparent"
    implicitWidth: Math.ceil(bubble.implicitWidth)
    implicitHeight: Math.ceil(bubble.implicitHeight)

    anchor {
      id: tooltipAnchor
      window: win
      adjustment: PopupAdjustment.Slide
      edges: Edges.Top | Edges.Left
      gravity: Edges.Bottom | Edges.Right
      rect.width: 1
      rect.height: 1

      onAnchoring: {
        var target = win.host.tooltipTarget
        if (!win.host.targetBelongsToWindow(target, win)) return
        var point = win.contentItem.mapFromItem(target, target.width / 2 - tooltipWindow.implicitWidth / 2, 0)
        tooltipAnchor.rect.x = Math.round(point.x)
        tooltipAnchor.rect.y = win.height + Style.space(6)
      }
    }

    Rectangle {
      id: bubble
      implicitWidth: tipLabel.implicitWidth + Style.space(20)
      implicitHeight: tipLabel.implicitHeight + Style.space(10)
      radius: Style.space(8)
      color: Commons.Color.tooltip.background
      border.width: 1
      border.color: Util.alpha(Commons.Color.tooltip.text, 0.12)

      Text {
        id: tipLabel
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: win.host.tooltipText
        color: Commons.Color.tooltip.text
        font.family: win.host.uiFamily
        font.pixelSize: Style.space(12) + win.host.ds.textBump
      }
    }
  }
}
