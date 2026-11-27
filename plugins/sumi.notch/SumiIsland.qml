import QtQuick
import QtQuick.Effects
import qs.Commons

// The surface every Sumi island draws: the pill itself and every card that
// hangs under it. Black, fully opaque, no outline — depth comes from a soft
// ambient shadow all round and the faintest light along the top edge, the way
// the reference does it.
//
// Use it as the parent of a card's content; set `radius`. The card's own
// content should be a sibling of `content`, clipped to the card.
Item {
  id: island

  property real radius: Style.space(defaults.radius)
  property color color: defaults.color
  // Fades the shadow out with the card's own appear animation, so a closing
  // card does not leave a grey halo behind for a moment.
  property real strength: 1
  // Cards that hang under the pill lose their top corners so the two read as
  // one shape. Wings = which corners round: 0 = none, 1 = bottom only.
  property bool flushTop: false
  property bool edgeLight: true
  // Whether the shadow spreads above the card too. A card hanging under the
  // bar turns it off: its shadow would lie over the bar, and the blur behind
  // the overlay would smear the bar's icons through it.
  property bool shadowAbove: true

  // The soft, wide ambient pass: barely there at the rim, spreading far.
  readonly property int ambientRadius: Style.space(48)
  readonly property int ambientOffset: Style.space(14)
  // The tight pass that keeps the card from floating off the wallpaper.
  readonly property int contactRadius: Style.space(14)
  readonly property int contactOffset: Style.space(3)

  QtObject {
    id: defaults
    readonly property real radius: 18
    readonly property color color: "#0A0A0A"
  }

  // The shadow, drawn from the card's rounded rectangle (RectangularShadow:
  // a real soft falloff, nothing cropped). Two passes: a wide, faint ambient
  // one and a tight contact one under the edge.
  //
  // A card hanging under the bar keeps its shadow off the bar: each pass
  // starts one blur radius below the card's top, so it has faded out by the
  // time it reaches that edge, and anything left above is clipped.
  Item {
    id: shadowClip
    x: -island.ambientRadius * 2
    y: island.shadowAbove ? -island.ambientRadius * 2 : 0
    width: island.width + island.ambientRadius * 4
    height: island.height + island.ambientRadius * 2 - y
    clip: !island.shadowAbove

    RectangularShadow {
      readonly property real inset: island.shadowAbove ? 0 : island.ambientRadius
      x: -shadowClip.x
      y: -shadowClip.y + inset
      width: island.width
      height: Math.max(0, island.height - inset)
      radius: island.radius
      offset.y: island.ambientOffset
      blur: island.ambientRadius
      color: Qt.rgba(0, 0, 0, 0.5 * island.strength)
    }

    RectangularShadow {
      readonly property real inset: island.shadowAbove ? 0 : island.contactRadius
      x: -shadowClip.x
      y: -shadowClip.y + inset
      width: island.width
      height: Math.max(0, island.height - inset)
      radius: island.radius
      offset.y: island.contactOffset
      blur: island.contactRadius
      color: Qt.rgba(0, 0, 0, 0.35 * island.strength)
    }
  }

  // The card itself. Opaque: nothing behind it shows through.
  Rectangle {
    id: fill
    anchors.fill: parent
    antialiasing: true
    // Flush-top cards square off their top edge (so the card's top
    // disappears into the pill above it) and nothing more: the card's own
    // content is clipped to this fill, which rounds only the bottom then.
    radius: island.radius
    topLeftRadius: island.flushTop ? 0 : island.radius
    topRightRadius: island.flushTop ? 0 : island.radius
    color: island.color
  }

  // A hairline of light along the top: the only edge the reference shows,
  // and only on cards that hang freely.
  Rectangle {
    visible: island.edgeLight && !island.flushTop
    anchors.top: parent.top
    anchors.topMargin: 1
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.max(0, island.width - 2 * island.radius)
    height: 1
    color: Qt.rgba(1, 1, 1, 0.07 * island.strength)
  }
}