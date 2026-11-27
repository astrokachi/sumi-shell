import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons as Commons

// OverlayWindow's interface, but the surface is mapped once and parked rather
// than mapped fresh on every open. A fresh fullscreen surface cost ~250 ms per
// open (window setup, scale handshake, first frame, then the layer fade);
// a parked one only has to draw the next frame. While hidden it is
// transparent, takes no keyboard focus and has an empty input region, the way
// the notification surface idles, so clicks fall through to the desktop.
PanelWindow {
  id: window

  // Whether the overlay is showing. Drive this instead of visible.
  property bool shown: false
  property int shownLayer: WlrLayer.Overlay
  property int shownKeyboardFocus: WlrKeyboardFocus.Exclusive

  property var targetScreen: focusedScreen()

  // A press on any other monitor while shown. Connect it to the same close
  // as the overlay's own click-outside area.
  signal dismissRequested()

  DismissTwins {
    active: window.shown && window.shownKeyboardFocus !== WlrKeyboardFocus.None
    ownScreen: window.targetScreen
    onDismissed: window.dismissRequested()
  }

  function focusedScreen() {
    var monitor = Hyprland.focusedMonitor
    var name = monitor ? String(monitor.name || "") : ""
    for (var i = 0; i < Quickshell.screens.length; i++) {
      if (Quickshell.screens[i].name === name) return Quickshell.screens[i]
    }
    return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
  }

  // Opening settles in on a gentle spring; closing fades out quicker, with no
  // bounce. Input and focus follow `shown` at once; only the drawing moves.
  // Off with Hyprland's animations (Style.duration).
  property bool animateReveal: true
  // Where the settle grows from, in this window's coordinates: the glyph
  // that opened it, when there is one (`revealFrom`, a Qt.point), else a
  // point on the screen named by `revealOrigin`: the edge a card hangs on,
  // or the middle for a dialog with nothing to point at. The whole surface
  // scales toward that point, so a card far from it also drifts a few pixels
  // toward where it came from, and goes back there when it closes.
  property int revealOrigin: Item.Center
  property var revealFrom: null
  readonly property point revealPoint: {
    if (revealFrom) return Qt.point(revealFrom.x, revealFrom.y)
    var w = width, h = height, o = revealOrigin
    var x = (o === Item.TopLeft || o === Item.Left || o === Item.BottomLeft) ? 0
      : (o === Item.TopRight || o === Item.Right || o === Item.BottomRight) ? w : w / 2
    var y = (o === Item.TopLeft || o === Item.Top || o === Item.TopRight) ? 0
      : (o === Item.BottomLeft || o === Item.Bottom || o === Item.BottomRight) ? h : h / 2
    return Qt.point(x, y)
  }
  readonly property real reveal: revealSpring.value
  SumiTokens { id: motion }
  SumiSpring {
    id: revealSpring
    animated: window.animateReveal && Commons.Style.duration(1) > 0
    response: window.shown ? motion.openResponse : motion.closeResponse
    dampingRatio: window.shown ? motion.openDamping : motion.closeDamping
    target: window.shown ? 1 : 0
  }

  // Follow focus at open. Only a monitor change re-creates the surface; on
  // the same monitor this assignment is a no-op.
  onShownChanged: if (shown) targetScreen = focusedScreen()

  Connections {
    target: Quickshell
    function onScreensChanged() {
      if (Quickshell.screens.indexOf(window.targetScreen) < 0) {
        window.targetScreen = null
        // Let the removed output finish closing its old window before mapping
        // a replacement, rather than recreating it during Qt's teardown.
        Qt.callLater(function() {
          if (!window.targetScreen) window.targetScreen = window.focusedScreen()
        })
      }
    }
  }

  visible: !!targetScreen
  screen: targetScreen
  // Parked, the surface shrinks to one pixel in the corner. Hyprland blurs a
  // blurred layer wherever what is under it changes, even a transparent one,
  // and four parked fullscreen layers halved the frame rate (30 FPS over
  // video). Opening grows it back; that is a resize, not a new surface.
  readonly property bool parked: !shown && reveal <= 0 && !revealSpring.moving
  anchors { top: true; left: true; bottom: !parked; right: !parked }
  implicitWidth: 1
  implicitHeight: 1
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: shownLayer
  WlrLayershell.keyboardFocus: shown ? shownKeyboardFocus : WlrKeyboardFocus.None

  // The whole surface takes input while shown (a click outside the card
  // closes it); none while parked.
  Item { id: inputCover; anchors.fill: parent }
  mask: Region { item: window.shown ? inputCover : null }

  // Opacity rather than visible keeps keyboard handling live from the first
  // frame, so a search keystroke right after the shortcut is not lost.
  Binding {
    target: window.contentItem
    property: "opacity"
    // Opaque well before the settle ends, so it reads as arriving, not fading.
    value: Math.max(0, Math.min(1, window.reveal / motion.opaqueAt))
  }
  Scale {
    id: revealScale
    origin.x: window.revealPoint.x
    origin.y: window.revealPoint.y
    xScale: motion.settleFrom + (1 - motion.settleFrom) * window.reveal
    yScale: xScale
  }
  Component.onCompleted: window.contentItem.transform = [revealScale]

  // Right-to-left languages read the overlay mirrored.
  Binding {
    target: window.contentItem
    property: "LayoutMirroring.enabled"
    value: Commons.I18n.rightToLeft
  }
  Binding {
    target: window.contentItem
    property: "LayoutMirroring.childrenInherit"
    value: true
  }
}
