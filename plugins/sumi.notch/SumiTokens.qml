import QtQuick
import qs.Commons as Commons
import "SumiMotion.js" as SumiMotion

// The Sumi design system as one object: type, ink, surfaces, shape and
// motion for every surface the shell draws. Colours derive from the active
// Omarchy theme (the Sumi theme supplies the palette), so a theme change
// still carries through.
QtObject {
  id: ds

  // Type: one family for every interface surface, a Japanese companion,
  // and the system monospace for figures and keys.
  readonly property string fontUi: "Inter"
  readonly property string fontJp: "Zen Kaku Gothic New"
  readonly property string fontMono: "JetBrainsMono Nerd Font"
  // Added to every text size on the bar, control center and launcher (and
  // the menu, which reads the same setting): bar.notch.textBump in
  // shell.json, in px. Icons stay their size.
  property int textBump: 0

  // Ink, from strongest to quietest. Secondary inks are the primary at
  // lower opacity so they sit on any surface.
  readonly property color ink: Commons.Color.foreground
  readonly property color ink2: Qt.rgba(ink.r, ink.g, ink.b, 0.64)
  readonly property color ink3: Qt.rgba(ink.r, ink.g, ink.b, 0.56)
  readonly property color paper: Commons.Color.background
  // Shu red: alerts, recording, errors. Never decoration.
  readonly property color signal: Commons.Color.bar.active

  // Surfaces: a panel is ink-dark and nearly opaque; tiles and rows inside
  // it are lifted with a wash of ink rather than a new colour.
  readonly property color panel: Qt.rgba(paper.r, paper.g, paper.b, 0.96)
  readonly property color raised: Qt.rgba(ink.r, ink.g, ink.b, 0.05)
  readonly property color raised2: Qt.rgba(ink.r, ink.g, ink.b, 0.09)
  readonly property color line: Qt.rgba(ink.r, ink.g, ink.b, 0.09)
  readonly property color highlight: Qt.rgba(1, 1, 1, 0.06)
  readonly property color sel: Qt.rgba(ink.r, ink.g, ink.b, 0.08)
  readonly property color on: ink
  readonly property color onInk: paper
  readonly property color notch: "#0A0A0A"
  // The one fill every island wears: the pill and each card under it, so
  // the two read as one shape hanging from the top edge.
  readonly property color island: "#0A0A0A"

  // Shape: concentric radii, inner = outer minus padding.
  readonly property real rPanel: 14
  // Every card hanging under the pill: a softer corner than a panel, as in
  // the reference, and the same on the launcher, control center and tray.
  readonly property real rIsland: 20
  readonly property real rTile: 12
  readonly property real rRow: 8
  readonly property real rChip: 6
  readonly property real rDock: 20
  readonly property real rApp: 11

  readonly property real iconStroke: 1.4

  // Motion. The grammar every surface follows:
  //
  //  1. Everything comes from somewhere. A card grows from the glyph that
  //     opened it; with no trigger (a keybinding), from the edge it hangs on.
  //     It leaves the way it came, so the eye knows where to look for it
  //     again. Scale toward the source, never from a surface's own middle
  //     unless it is a dialog with nothing to point at.
  //  2. Space moves on springs, state on tweens. Position and size are
  //     physical and must be interruptible: reopening mid-close turns around
  //     rather than restarting (SumiSpring). Colour, opacity and other
  //     state changes are short ease-out tweens; they have nowhere to go.
  //  3. Arrivals take their time; departures don't. Open on a gentle spring
  //     with a touch of overshoot; close critically damped and quicker. A
  //     dismissal is the user's decision already made.
  //  4. Depth has a direction. Going into a submenu moves content toward
  //     the leading edge; coming back moves it the other way.
  //  5. Feedback is immediate. Hover and press answer in hoverMs, the same
  //     both ways (a Behavior reads its duration before the state flips, so
  //     a split in/out timing comes out reversed).
  //  6. Small distances. Things settle from 95% and drift a few pixels; a
  //     shell is used hundreds of times a day, and big moves get tiring.
  //
  // Durations, for the tweens (every one also goes through Style.duration, so
  // Hyprland's animations off turns them off):
  readonly property int hoverMs: SumiMotion.hoverMs   // hover, press
  readonly property int stateMs: SumiMotion.stateMs   // toggles, segments, chevrons, folds
  readonly property int openMs: 160        // a fade that arrives
  readonly property int closeMs: 120       // a fade that leaves
  // How far a surface drifts toward or away from its source as it comes and
  // goes, in px before Style.space.
  readonly property int drift: 8
  // Moving a level deeper or back out in a menu: how far the rows travel.
  readonly property int depthShift: 14
  // A strong ease-out for things arriving or leaving: quick at the start,
  // where the eye is, then settling. For Easing.BezierSpline.
  readonly property var easeOut: [0.23, 1, 0.32, 1, 1, 1]
  // Springs (SumiSpring), in Apple's terms. Surfaces open on a gentle spring
  // that overshoots a touch and settles; they close critically damped and
  // quicker, with no bounce on the way out.
  readonly property real openResponse: 0.38
  readonly property real openDamping: 0.75
  readonly property real closeResponse: 0.24
  readonly property real closeDamping: 1
  // How small a surface starts as it settles in.
  readonly property real settleFrom: 0.95
  // How far into its spring a surface is fully opaque. Early, so it is there
  // at once and the spring shapes the settle rather than delaying the arrival.
  readonly property real opaqueAt: 0.35
}
