.pragma library

// Every number the island is built from, in one place. Geometry is in
// unscaled pixels (the island draws at the shell's own scale), motion is in
// milliseconds and bounce fractions.
//
// The island is one shape. Each form is a size that shape springs to, so
// these are the sizes it morphs between, not separate panels.

// ---- the shape ------------------------------------------------------------

var topMargin = 14
var idleWidth = 83
// The pill. Every form but one keeps this band at its top, so the shape always
// reads as the pill with something hanging underneath it rather than as a
// panel that has swallowed the clock. The menu is the exception: it is the
// pill grown in both directions, so its height replaces the band.
var idleHeight = 30
var formPad = 18
// How far Shadow.qml reaches below the shape, so the bar reserves room for it.
var shadowRoom = 10

// ---- the hover menu -------------------------------------------------------

// The capsule opened tall: the time with the whole date in the left wing, what
// is playing in the right, and one dot per destination on the rule under it.
// It is the same capsule as the clock, grown in both directions — the only
// form that does not hang a card below the pill band, because it has no card.
var menuWidth = 616
var menuHeight = 141

// A destination clicked in the menu opens the real panel rather than the
// hover wing: room for its header, a full column of controls and the foot
// that closes it.
var panelWidth = 438
var panelHeight = 535

// Edge to first ink, on all four sides of both wings.
var menuEdge = 32

// The right wing is a fixed column rather than a hug: the rule and the dot row
// under the media line need a width the title cannot move.
var menuStack = 234
var menuMediaArt = 34
var menuMediaArtRadius = 8
var menuMediaGap = 10

// Room above and below the rule that closes the media line.
var menuRuleGap = 6
var menuDotsGap = 3

// One dot per destination, on a 19px pitch. The active dot swells into a
// capsule inside its own slot, so running the pointer down the row never
// shifts the dots out from under it — the wide pitch is the price of that:
// it is what leaves the capsule air on both sides without moving a neighbour.
var menuDot = 8
var menuDotGap = 11
var menuDotActive = 26
var menuDotHeight = 14
// The reach is wider and taller than the dot, because an 8px pip is not a
// pointer target; it tiles the row, so no two dots claim the same pointer.
var menuDotReach = 26
// Quieter than any text: the dots are a whisper until one is picked.
var menuDotQuiet = 0.18

// The clock's box carries its own leading above the caps, so centring the two
// texts leaves the ink a few pixels low. This puts the ink on the centre line.
var menuClockLift = 3
// The right wing sits a little below the centre line for the same reason from
// the other side: its rule and dots are the heaviest ink at the bottom, and
// the reference holds them just under centre.
var menuStackDrop = 2

// Type at the sizes the menu reads at, rather than the island's 14: open, the
// time is the loudest thing the island draws.
var menuClockSize = 37
var menuDateSize = 13
var menuTitleSize = 13
var menuArtistSize = 12
// The date and the artist, which sit under the time and the title.
var menuInkQuiet = 0.47

// ---- forms ----------------------------------------------------------------

var launchWidth = 500
// Taller than the pill, because the pill's row becomes a search field once
// the launcher opens. The rows start strictly below it.
var launchHeader = 56
var rowHeight = 48
var rowGap = 4
// How many rows a list card shows at once. It is a viewport, not a cap: every
// row is laid out and the list scrolls past this many.
var maxRows = 6
// The rounded-square icon tile at the head of every list row.
var rowIcon = 30
var rowIconInset = 9

var controlWidth = 520
var controlHeight = 400
var controlPad = 18

var mediaWidth = 380
var mediaHeight = 168

var powerWidth = 460
var powerHeight = 128

var themeWidth = 600

// The theme card, measured off the reference at 128 CSS px per card width:
// one header band, then a hero row at twice the height of every row under it.
// Rows sit edge to edge — the card has no gap between them — with the hero's
// own background being the only thing that parts it from the row below.
var themeHeader = 52
// Rows start 8 below the rule, and the card ends 10 under the last row: the
// same asymmetry the reference draws, so the list never reads as floating.
var themeRuleGap = 8
var themePad = 10
var themeRowHeight = 40
var themeRowGap = 4
// A theme's palette cannot reach the switcher (there is no static palette
// file), so the hero row trades its dots for the wallpaper: the theme's own
// preview, clipped square to this width on the row's right half.
var themeArt = 170
var themeRowRadius = 12
// Header: the magnifier's ink sits a little left of the rows it heads.
var themeGlyphInset = 10
var themeGlyphSize = 13
var themeGlyphGap = 9
var themePlaceholderSize = 13
var themePlaceholderInk = 0.47
var themeCounterSize = 11
var themeCounterInk = 0.44
var themeLabelSize = 12
var themeLabelInk = 0.78
var themeLabelLead = 14
var themeDotsBottom = 14
var themeDot = 6
var themeDotPitch = 11
// The filled dot on a theme row is one glyph of the island's icon font, drawn
// at a size whose bowl lands on the reference's 6 px dot.
var themeDotGlyphSize = 8
var themeTopInset = 8

// The OSD is the pill, not a card: a hair taller than the resting capsule and
// barely wider, so a volume step reads as the clock leaning over to speak.
var osdWidth = 280
var osdHeight = 45
var osdDuration = 1600
// One line, measured from the left: glyph, track, readout. The track takes
// whatever the two ends leave it, so a longer percentage shortens the bar
// instead of pushing the card wider.
var osdPad = 12
var osdIconGap = 13
var osdReadoutGap = 16
var osdTrackHeight = 5
var osdGlyphSize = 17
var osdMessageSize = 13
var osdValueSize = 11

// ---- split (the menu held open while the pointer stays down) -------------

var splitHold = 480

// ---- fullscreen -----------------------------------------------------------

var hideOut = 160
var hideIn = 220

// ---- type -----------------------------------------------------------------

var fontSize = 13
// Inter at 13 sets "21:14" wider than the reference face does; this pulls the
// clock in to the same 31px so the pill keeps its 25px padding at 83 wide.
var clockTracking = -1.2
var fontUi = "Inter"
var fontIcon = "JetBrainsMono Nerd Font"

// The pill is a capsule. Everything that grows out of it is a card: one
// radius, the same on every form, so a panel never reads as a stretched pill.
function corner(h) {
  if (h <= idleHeight) return h / 2
  return Math.min(h / 2, 22)
}

// The hover menu and the card it expands into are one step softer than the
// list cards, which is what makes the pill read as a capsule still growing.
var menuRadius = 26

// ---- surfaces -------------------------------------------------------------
//
// One black, no outline anywhere, and a single hairline weight for the rules
// that separate a form's header from its body. The depth comes from the
// shadow, never from a stroke.

var surface = "#000000"
// A row or a well that has to sit above the surface without a border.
var raised = "#1c1c1c"
var raisedQuiet = "#141414"
var hairline = 0.07
var inkQuiet = 0.38
var inkFaint = 0.30

// ---- glyphs ---------------------------------------------------------------
//
// Font Awesome codepoints, which every Nerd Font carries. Kept here so the
// whole island speaks one icon set.

var glyph = {
  search: "",
  clipboard: "",
  palette: "",
  power: "",
  lock: "",
  moon: "",
  refresh: "",
  signout: "",
  wifi: "",
  bluetooth: "",
  volume: "",
  volumeMute: "",
  sun: "",
  music: "",
  play: "",
  pause: "",
  previous: "",
  next: "",
  bell: "",
  gear: "",
  battery: "",
  chevron: "",
  chevronRight: "",
  arrowLeft: "",
  terminal: "",
  check: ""
}

// ---- motion ---------------------------------------------------------------

// response is how long the motion takes to arrive; bounce is how far past
// the target it overshoots (0 settles dead, 1 is very loose).
var expandResponse = 240
var collapseResponse = 190
var hoverResponse = 180
var arriveBounce = 0.15
var departBounce = 0.05

// Content inside a form fades in just after the shape starts growing and
// leaves before it shrinks, so the shape leads and the text follows.
var contentLead = 40
var contentIn = 150
var contentOut = 90

var fadeIn = 90
var fadeOut = 60

// How long a glyph has to stay under the pointer before the menu commits to
// its form. Sweeping the row retargets this timer, so it never fires every
// destination on the way past. Leaving the shape still waits `leaveDelay`.
var intentDelay = 100
var leaveDelay = 320
