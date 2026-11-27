// Where an overlay card comes from. A card hanging under the bar scales from
// the glyph that opened it rather than from its own centre: the move tells the
// eye where the surface came from, and where it will go back to.
//
// The bar and its overlays are screen-local windows anchored at 0,0, so scene
// x maps between them. With no trigger (a keybinding or an IPC command), use
// the card's top centre: a dialog has no origin to claim.
.pragma library

// The tween durations every surface shares, in ms before Style.duration (which
// turns them off along with Hyprland's animations). SumiTokens exposes them
// too; files without a tokens object import this one.
//  hoverMs: hover and press. Quick enough to feel attached to the pointer.
//  stateMs: a control changing state: a toggle, a segment, a chevron turning,
//           a section folding. Long enough to see which way it went.
var hoverMs = 120
var stateMs = 180

function originX(card, anchor, fallback) {
  if (!card) return 0
  var to = fallback === undefined ? card.width / 2 : fallback
  if (!anchor) return to
  var at = anchor.mapToItem(null, anchor.width / 2, 0).x
  var cardX = card.mapToItem(null, 0, 0).x
  return Math.max(0, Math.min(card.width, at - cardX))
}
