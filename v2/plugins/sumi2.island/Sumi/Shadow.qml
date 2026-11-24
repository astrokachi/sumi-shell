import QtQuick
import QtQuick.Effects

// The capsule's shadow.
//
// A real blur, not a stack of copies. The stack this replaces drew a handful
// of rectangles that grew outward while fading; every one of them left a
// riser where its own edge landed, and the risers lined up into the faint
// bright rim that read as a stroke drawn around the capsule. A blur has no
// edges to stack, so the shape simply sits in the air.
//
// Two passes, because one cannot do both jobs: a wide ambient pass that drops
// off over tens of pixels and makes the capsule float, and a tight contact
// pass under its bottom edge so it does not look pasted onto the wallpaper.
Item {
  id: shadow

  // The capsule's own corner radius, handed in by the surface.
  property real radius: 17

  // 0 fades the shadow out entirely, which the lighter tones use.
  property real strength: 1

  property real ambientBlur: 36
  property real ambientDrop: 10
  property real ambientAlpha: 0.58

  property real contactBlur: 12
  property real contactDrop: 3
  property real contactAlpha: 0.34

  RectangularShadow {
    anchors.fill: parent
    radius: shadow.radius
    blur: shadow.ambientBlur
    offset: Qt.point(0, shadow.ambientDrop)
    spread: 0
    color: Qt.rgba(0, 0, 0, shadow.ambientAlpha * shadow.strength)
  }

  RectangularShadow {
    anchors.fill: parent
    radius: shadow.radius
    blur: shadow.contactBlur
    offset: Qt.point(0, shadow.contactDrop)
    spread: 0
    color: Qt.rgba(0, 0, 0, shadow.contactAlpha * shadow.strength)
  }
}
