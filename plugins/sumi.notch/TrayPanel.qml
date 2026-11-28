import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import qs.Commons
import qs.Commons as Commons
import "SumiMotion.js" as SumiMotion

// The tray, in the Sumi style: the apps still running after their windows
// closed, dropped from the chevron in the bar.
//
// - A click on an app brings it back (its primary action); an app that only
//   has a menu opens the menu instead. A middle click is its secondary action.
// - The end of each row is the app's menu: a full-height segment, or a right
//   click anywhere on the row. The menu unfolds in place under its app, one
//   at a time; submenus open within it, with a way back at their top.
// - Keys: ↑/↓ (k/j) move, Enter or Space acts, → (l) unfolds a menu or
//   enters a submenu, ← (h) steps back out, Esc steps back, then closes.
//   A click outside closes.
//
// Menus are drawn here rather than by the app: Quickshell can't display a
// platform menu in this shell (it isn't a QApplication), so they are read
// through QsMenuOpener and laid out as Sumi rows.
//
// Mapped once and parked in a one-pixel corner while closed, like the
// calendar: opening is a resize, not a new surface.
PanelWindow {
  id: tray

  required property var host
  required property var bar
  required property string screenName
  // The chevron in the bar; the card hangs from its right edge.
  required property Item anchorItem

  readonly property var ds: host.ds
  readonly property bool wanted: host.trayScreen === screenName
  readonly property color ink: ds.ink
  readonly property string family: ds.fontUi
  readonly property int bump: ds.textBump

  property bool hadItems: false
  readonly property var items: {
    var values = SystemTray.items.values
    var out = []
    for (var i = 0; i < values.length; i++) if (values[i].status !== Status.Passive) out.push(values[i])
    return out
  }
  onItemsChanged: {
    // The last app quit while the list was open: nothing left to show.
    if (wanted && items.length === 0 && hadItems) host.closeTray()
    hadItems = items.length > 0
    if (expandedItem && items.indexOf(expandedItem) < 0) collapse()
  }

  function itemTitle(item) {
    if (!item) return ""
    var title = String(item.title || item.tooltipTitle || item.id || "")
    // Some apps name their item after an internal id; make it readable.
    return title.replace(/[_-]+/g, " ").replace(/^\w/, function(c) { return c.toUpperCase() })
  }

  function itemDetail(item) {
    if (!item) return ""
    if (item.status === Status.NeedsAttention) return "Needs attention"
    var tip = String(item.tooltipDescription || "").replace(/<[^>]*>/g, "").trim()
    return tip.split("\n")[0]
  }

  function iconIsSymbolic(icon) {
    var name = String(icon || "").split("?")[0]
    return name.slice(-9) === "-symbolic"
  }

  function entryLabel(entry) {
    // "&&" is a literal ampersand; a lone "&" marks a mnemonic.
    return String(entry && entry.text || "").replace(/&(?!&)/g, "")
  }

  // Many apps open their menu with their own name and a rule; the row above
  // already says it.
  function entryRedundant(entry, index) {
    if (depth > 0 || index > 1 || !entry) return false
    if (entry.isSeparator) return true
    return index === 0 && entryLabel(entry).toLowerCase() === itemTitle(expandedItem).toLowerCase()
  }

  // ---- actions -----------------------------------------------------------------

  function primary(item) {
    if (!item) return
    if (item.onlyMenu && item.hasMenu) { toggleExpanded(item); return }
    item.activate()
    host.closeTray()
  }

  function secondary(item) {
    if (!item) return
    item.secondaryActivate()
    host.closeTray()
  }

  function trigger(entry) {
    if (!entry || entry.isSeparator || !entry.enabled || settling) return
    if (entry.hasChildren) {
      enterSubmenu(entry, entryLabel(entry))
      return
    }
    entry.triggered()
    host.closeTray()
  }

  // ---- the unfolded app's menu, with submenus as a stack ---------------------

  property var expandedItem: null
  property var submenuStack: []
  readonly property int depth: submenuStack.length
  readonly property var menuEntries: depth > 0 ? submenuStack[depth - 1].opener.children : rootOpener.children
  readonly property string submenuTitle: depth > 0 ? submenuStack[depth - 1].title : ""
  // A rebuilt list lands its first row under a cursor that hasn't moved;
  // ignore clicks for a beat so one click doesn't go two levels deep.
  property bool settling: false

  QsMenuOpener {
    id: rootOpener
    menu: tray.expandedItem ? tray.expandedItem.menu : null
  }

  Component {
    id: openerComponent
    QsMenuOpener {}
  }

  Timer {
    id: settleTimer
    interval: 180
    onTriggered: tray.settling = false
  }

  function settle() {
    settling = true
    settleTimer.restart()
  }

  function clearSubmenus() {
    // Innermost first: an inner opener's entry belongs to its parent's children.
    var stack = submenuStack
    submenuStack = []
    for (var i = stack.length - 1; i >= 0; i--) stack[i].opener.destroy()
  }

  function expand(item) {
    if (!item || !item.hasMenu) return
    if (expandedItem === item) return
    clearSubmenus()
    expandedItem = item
    settle()
  }

  function collapse() {
    clearSubmenus()
    expandedItem = null
  }

  function toggleExpanded(item) {
    if (expandedItem === item) collapse()
    else expand(item)
  }

  function enterSubmenu(entry, title) {
    // Cleared first: the new level's entries can arrive at once and take
    // the keys (stepIntoMenu) before this returns.
    keyTarget = null
    var opener = openerComponent.createObject(tray, { menu: entry })
    submenuStack = submenuStack.concat([{ opener: opener, title: title, entry: entry }])
    settle()
  }

  // One step out: a submenu to its parent, a menu folds away.
  function back() {
    if (depth > 0) {
      var stack = submenuStack.slice()
      var top = stack.pop()
      submenuStack = stack
      top.opener.destroy()
      // Back on the entry the submenu came from.
      keyTarget = top.entry
      settle()
    } else if (expandedItem) {
      keyTarget = expandedItem
      collapse()
    }
  }

  // ---- keyboard ----------------------------------------------------------------

  // What the keys act on: an app, a menu entry, or the "back" row of a
  // submenu. Shown only while the keys are in use; the pointer takes over
  // again the moment it moves.
  property var keyTarget: null
  property bool keyboardActive: false
  readonly property var backTarget: ({ back: true })

  function focusables() {
    var out = []
    for (var i = 0; i < items.length; i++) {
      out.push(items[i])
      if (items[i] !== expandedItem) continue
      if (depth > 0) out.push(backTarget)
      var entries = menuEntries ? menuEntries.values : []
      for (var j = 0; j < entries.length; j++) {
        var entry = entries[j]
        if (entry.isSeparator || !entry.enabled || entryRedundant(entry, j)) continue
        out.push(entry)
      }
    }
    return out
  }

  function moveKey(step) {
    var list = focusables()
    if (list.length === 0) return
    var at = list.indexOf(keyTarget)
    keyTarget = at < 0 ? list[step > 0 ? 0 : list.length - 1] : list[Math.max(0, Math.min(list.length - 1, at + step))]
    keyboardActive = true
  }

  function isApp(target) { return items.indexOf(target) >= 0 }

  function keyActivate() {
    var t = keyTarget
    if (!t) return
    if (t === backTarget) back()
    else if (isApp(t)) primary(t)
    else trigger(t)
  }

  // A menu arrives from its app a moment after it is asked for; the keys
  // step into it once its entries are there.
  property bool keyIntoMenu: false
  readonly property int menuCount: expandedItem && menuEntries ? menuEntries.values.length : 0
  onMenuCountChanged: if (keyIntoMenu && menuCount > 0) { keyIntoMenu = false; stepIntoMenu() }

  function stepIntoMenu() {
    var list = focusables()
    // The first entry after the app, or after a submenu's back row.
    var from = depth > 0 ? list.indexOf(backTarget) : list.indexOf(expandedItem)
    if (from >= 0 && from + 1 < list.length && !isApp(list[from + 1])) keyTarget = list[from + 1]
    // A submenu with nothing to choose: the way back is the only stop.
    else if (depth > 0) keyTarget = backTarget
    keyboardActive = true
  }

  function keyRight() {
    var t = keyTarget
    if (!t) return
    if (isApp(t)) {
      if (!t.hasMenu) return
      if (expandedItem === t && menuCount > 0) { stepIntoMenu(); return }
      keyIntoMenu = true
      expand(t)
    } else if (t !== backTarget && t.hasChildren) {
      keyIntoMenu = true
      trigger(t)
    }
    // Entries already to hand (or as many as before) never change the count.
    Qt.callLater(function() {
      if (tray.keyIntoMenu && tray.menuCount > 0) { tray.keyIntoMenu = false; tray.stepIntoMenu() }
    })
  }

  function keyLeft() {
    if (!expandedItem) return
    back()
    keyboardActive = true
  }

  onWantedChanged: {
    if (wanted) {
      // Reopened mid-close, the rows are still up: don't make them leave
      // and come back.
      if (appear <= 0) startRipple()
      latchAnchor()
      keyTarget = null
      keyboardActive = false
      Qt.callLater(function() { if (tray.wanted) card.forceActiveFocus() })
    }
  }
  onSettledClosedChanged: {
    if (!settledClosed) return
    rippleAnim.stop()
    ripple = 0
    collapse()
    keyTarget = null
  }

  // ---- surface -----------------------------------------------------------------

  readonly property real appear: appearSpring.value
  SumiSpring {
    id: appearSpring
    animated: Style.duration(1) > 0
    response: tray.wanted ? tray.ds.openResponse : tray.ds.closeResponse
    dampingRatio: tray.wanted ? tray.ds.openDamping : tray.ds.closeDamping
    target: tray.wanted ? 1 : 0
  }
  readonly property bool settledClosed: !wanted && appear <= 0 && !appearSpring.moving

  // Opening ripples out from the middle of the card, as the control center
  // does: whatever sits at its centre arrives first and every row follows by
  // how far it is from there, each nudged a little early or late by where it
  // sits. One clock drives them all (`rippleIn`). Closing doesn't ripple: the
  // card fades as a whole, and the clock rewinds once it is gone.
  property real ripple: 1
  readonly property real rippleSpread: 0.42
  readonly property real rippleJitter: 0.1
  NumberAnimation {
    id: rippleAnim
    target: tray
    property: "ripple"
    from: 0
    to: 1
    duration: Style.duration(460)
  }
  function startRipple() {
    if (Style.duration(1) <= 0) { ripple = 1; return }
    rippleAnim.restart()
  }
  // How far along `item` is, 0 to 1, eased out. At rest it is just 1.
  function rippleIn(item) {
    if (ripple >= 1 || !item) return 1
    var c = item.mapToItem(card, item.width / 2, item.height / 2)
    var dx = c.x - card.width / 2
    var dy = c.y - card.height / 2
    var reach = Math.max(1, Math.sqrt(card.width * card.width + card.height * card.height) / 2)
    var d = Math.min(1, Math.sqrt(dx * dx + dy * dy) / reach)
    var h = Math.sin(Math.round(c.x) * 12.9898 + Math.round(c.y) * 78.233) * 43758.5453
    var nudge = h - Math.floor(h)
    var wait = d * rippleSpread + nudge * rippleJitter
    var p = (ripple - wait) / (1 - rippleSpread - rippleJitter)
    p = Math.max(0, Math.min(1, p))
    return 1 - Math.pow(1 - p, 3)
  }
  function rippleScale(item) { return 0.94 + 0.06 * rippleIn(item) }

  screen: bar.screen
  visible: !!bar.screen
  anchors { top: true; left: true; bottom: !settledClosed; right: !settledClosed }
  implicitWidth: 1
  implicitHeight: 1
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "sumi-tray"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  Item { id: inputCover; anchors.fill: parent }
  mask: Region { item: tray.wanted ? inputCover : null }

  Binding { target: tray.contentItem; property: "opacity"; value: Math.max(0, Math.min(1, tray.appear / tray.ds.opaqueAt)) }

  // Clicking on another monitor closes it too.
  DismissTwins {
    active: tray.wanted
    ownScreen: tray.screen
    onDismissed: tray.host.closeTray()
  }

  MouseArea {
    anchors.fill: parent
    onClicked: tray.host.closeTray()
  }

  // ---- where the card hangs ------------------------------------------------------

  // Read from the chevron as the tray opens and kept until it is gone. Bound
  // live, it fell back to the screen edge the moment the tray was let go, so
  // the card jumped right as it faded out; and the window is still one pixel
  // wide on the first frame of an opening. Measured against the bar, which
  // spans the screen and never parks.
  property real latchedRight: 0

  function latchAnchor() {
    if (!anchorItem || !bar || !bar.contentItem) return
    var p = anchorItem.mapToItem(bar.contentItem, anchorItem.width, 0)
    latchedRight = p.x
  }

  // The chevron moves when widgets come and go beside it; follow it while open.
  Connections {
    target: tray.anchorItem
    enabled: tray.wanted
    function onXChanged() { tray.latchAnchor() }
    function onWidthChanged() { tray.latchAnchor() }
  }

  readonly property real screenWidth: bar ? bar.width : width
  readonly property real rowH: Style.space(40)
  readonly property real entryH: Style.space(32)
  readonly property real menuSegment: Style.space(40)

  // ---- the card -------------------------------------------------------------------

  Rectangle {
    id: card
    width: Style.space(288)
    height: Math.min(cardBody.implicitHeight, Style.space(480)) + Style.space(12)
    x: Math.round(Math.max(Style.space(8), Math.min(tray.screenWidth - width - Style.space(8), tray.latchedRight + Style.space(8) - width)))
    // Under the bar's tray glyph, a little clear of the bar, in the bar's
    // colour (solid, glass or clear, as the bar is set).
    y: tray.host.barSize + Style.space(8)
    radius: tray.ds.rPanel
    color: tray.host.panelBackground
    border.width: 1
    border.color: tray.ds.line

    // Grows from its own centre, as the rows ripple out from there.
    transform: Scale {
      origin.x: card.width / 2
      origin.y: card.height / 2
      xScale: tray.ds.settleFrom + (1 - tray.ds.settleFrom) * tray.appear
      yScale: xScale
    }

    focus: tray.wanted
    Keys.onPressed: function(event) {
      var k = event.key
      var t = event.text
      if (k === Qt.Key_Escape) {
        if (tray.expandedItem) tray.back()
        else tray.host.closeTray()
      } else if (k === Qt.Key_Down || t === "j" || (k === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier))) tray.moveKey(1)
      else if (k === Qt.Key_Up || t === "k" || k === Qt.Key_Backtab) tray.moveKey(-1)
      else if (k === Qt.Key_Right || t === "l") tray.keyRight()
      else if (k === Qt.Key_Left || t === "h" || k === Qt.Key_Backspace) tray.keyLeft()
      else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) tray.keyActivate()
      else return
      event.accepted = true
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      hoverEnabled: true
      // The pointer takes over from the keys as soon as it moves.
      onPositionChanged: tray.keyboardActive = false
    }

    Column {
      id: cardBody
      x: Style.space(6)
      y: Style.space(6)
      width: parent.width - Style.space(12)

      Item {
        id: header
        width: parent.width
        height: Style.space(30)
        opacity: tray.rippleIn(header)
        scale: tray.rippleScale(header)

        Row {
          x: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(6)

          Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: "Running in background"
            color: tray.ds.ink2
            font.family: tray.family
            font.pixelSize: 12 + tray.bump
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: String(tray.items.length)
            visible: tray.items.length > 0
            color: tray.ds.ink3
            font.family: tray.family
            font.pixelSize: 12 + tray.bump
            font.features: { "tnum": 1 }
          }
        }
      }

      // Opened from a binding with nothing running.
      Text {
        id: emptyNote
        visible: tray.items.length === 0
        opacity: tray.rippleIn(emptyNote)
        scale: tray.rippleScale(emptyNote)
        x: Style.space(8)
        width: parent.width - Style.space(16)
        bottomPadding: Style.space(10)
        textFormat: Text.PlainText
        text: "Apps that keep running after you close them show up here."
        wrapMode: Text.WordWrap
        color: tray.ds.ink3
        font.family: tray.family
        font.pixelSize: 12 + tray.bump
      }

      Flickable {
        id: flick
        width: parent.width
        height: Math.min(contentHeight, Style.space(480) - Style.space(30))
        contentWidth: width
        contentHeight: appList.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Column {
          id: appList
          width: flick.width
          spacing: Style.space(2)

          Repeater {
            model: tray.items

            delegate: Column {
              id: app
              required property var modelData
              readonly property string detail: tray.itemDetail(modelData)
              readonly property bool expanded: tray.expandedItem === modelData
              readonly property bool keyed: tray.keyboardActive && tray.keyTarget === modelData

              width: appList.width

              // ---- the app ----------------------------------------------------
              Item {
                id: appRow
                width: parent.width
                height: tray.rowH
                opacity: tray.rippleIn(appRow)
                scale: tray.rippleScale(appRow)

                Rectangle {
                  anchors.fill: parent
                  radius: tray.ds.rRow
                  color: app.expanded ? tray.ds.raised2
                    : (rowHover.hovered && !tray.keyboardActive) || app.keyed ? tray.ds.raised2 : "transparent"
                }

                // The main part: brings the app back.
                Item {
                  id: mainPart
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  anchors.right: menuPart.visible ? menuPart.left : parent.right

                  TrayIcon {
                    id: appIcon
                    x: Style.space(9)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    icon: app.modelData.icon
                  }

                  Column {
                    anchors.left: appIcon.right
                    anchors.leftMargin: Style.space(10)
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                      width: parent.width
                      textFormat: Text.PlainText
                      text: tray.itemTitle(app.modelData)
                      elide: Text.ElideRight
                      color: tray.ink
                      font.family: tray.family
                      font.pixelSize: 13 + tray.bump
                    }

                    Text {
                      width: parent.width
                      visible: app.detail !== ""
                      textFormat: Text.PlainText
                      text: app.detail
                      elide: Text.ElideRight
                      color: app.modelData.status === Status.NeedsAttention ? tray.ds.signal : tray.ds.ink2
                      font.family: tray.family
                      font.pixelSize: 11 + tray.bump
                    }
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: function(mouse) {
                      tray.keyTarget = app.modelData
                      if (mouse.button === Qt.RightButton) tray.toggleExpanded(app.modelData)
                      else if (mouse.button === Qt.MiddleButton) tray.secondary(app.modelData)
                      else tray.primary(app.modelData)
                    }
                  }
                }

                // The menu part: the full height of the row, set off by a
                // hairline, so it is an easy target rather than a glyph.
                Item {
                  id: menuPart
                  visible: app.modelData.hasMenu
                  anchors.right: parent.right
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: tray.menuSegment

                  Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: parent.height - Style.space(18)
                    color: tray.ds.line
                    opacity: menuHover.hovered || app.expanded ? 0 : 1
                  }

                  Rectangle {
                    anchors.fill: parent
                    anchors.margins: Style.space(3)
                    radius: tray.ds.rChip
                    color: menuHover.hovered ? tray.ds.raised2 : "transparent"
                  }

                  SumiIcon {
                    anchors.centerIn: parent
                    name: "chevron"
                    size: 14
                    stroke: 1.6
                    color: menuHover.hovered || app.expanded ? tray.ink : tray.ds.ink2
                    rotation: app.expanded ? -90 : 90
                    Behavior on rotation {
                      NumberAnimation { duration: Style.duration(SumiMotion.stateMs); easing.type: Easing.OutCubic }
                    }
                  }

                  HoverHandler { id: menuHover; cursorShape: Qt.PointingHandCursor }
                  TapHandler {
                    onTapped: {
                      tray.keyTarget = app.modelData
                      tray.toggleExpanded(app.modelData)
                    }
                  }
                }

                HoverHandler { id: rowHover }
              }

              // ---- its menu, unfolded in place ------------------------------
              // Drops open and lifts away on a spring, as the control
              // center's folds do; a menu opened and closed in quick
              // succession turns around smoothly.
              Item {
                id: fold
                width: parent.width
                visible: height > 0.5
                readonly property real drop: dropSpring.value
                // Eased, so moving into a submenu resizes smoothly.
                property real bodyHeight: menuColumn.implicitHeight + Style.space(4)
                Behavior on bodyHeight {
                  enabled: fold.drop === 1
                  NumberAnimation { duration: Style.duration(SumiMotion.stateMs); easing.type: Easing.OutCubic }
                }
                height: Math.max(0, fold.drop) * bodyHeight
                clip: true

                SumiSpring {
                  id: dropSpring
                  animated: Style.duration(1) > 0 && tray.wanted
                  response: app.expanded ? 0.36 : tray.ds.closeResponse
                  dampingRatio: app.expanded ? 0.8 : tray.ds.closeDamping
                  target: app.expanded ? 1 : 0
                }

                Column {
                  id: menuColumn
                  y: Style.space(2)
                  width: parent.width
                  opacity: Math.max(0, Math.min(1, fold.drop))
                  scale: 0.97 + 0.03 * Math.max(0, Math.min(1, fold.drop))
                  transformOrigin: Item.Top

                  // The way out of a submenu, naming where it is.
                  EntryRow {
                    visible: app.expanded && tray.depth > 0
                    width: menuColumn.width
                    glyph: "back"
                    label: tray.submenuTitle
                    keyed: tray.keyboardActive && tray.keyTarget === tray.backTarget
                    onActivated: if (!tray.settling) tray.back()
                  }

                  Repeater {
                    model: app.expanded ? tray.menuEntries : []

                    delegate: EntryRow {
                      required property var modelData
                      required property int index

                      width: menuColumn.width
                      entry: modelData
                      hidden: tray.entryRedundant(modelData, index)
                      keyed: tray.keyboardActive && tray.keyTarget === modelData
                      onActivated: tray.trigger(modelData)
                    }
                  }

                  // A menu still on its way from the app.
                  Text {
                    visible: app.expanded && tray.menuEntries && tray.menuEntries.values.length === 0
                    x: Style.space(37)
                    height: tray.entryH
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.PlainText
                    text: "No menu items"
                    color: tray.ds.ink3
                    font.family: tray.family
                    font.pixelSize: 12 + tray.bump
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  // One entry of an app's menu, indented under the app's name: a separator,
  // or a row with a check (or the entry's icon), its label, and a chevron
  // when it opens a submenu. With `glyph` set and no entry, it is the back row.
  component EntryRow: Item {
    id: row
    property var entry: null
    property bool hidden: false
    property bool keyed: false
    property string glyph: ""
    property string label: ""
    signal activated()

    readonly property bool separator: !!entry && entry.isSeparator
    readonly property bool enabledEntry: !entry || entry.enabled
    readonly property bool checkable: !!entry && entry.buttonType !== QsMenuButtonType.None
    readonly property string text: entry ? tray.entryLabel(entry) : label

    height: hidden ? 0 : separator ? Style.space(9) : tray.entryH
    visible: !hidden
    opacity: enabledEntry ? 1 : 0.4

    Rectangle {
      visible: row.separator
      anchors.verticalCenter: parent.verticalCenter
      x: Style.space(37)
      width: parent.width - x - Style.space(10)
      height: 1
      color: tray.ds.line
    }

    Rectangle {
      visible: !row.separator
      anchors.fill: parent
      anchors.leftMargin: Style.space(28)
      radius: tray.ds.rRow
      color: (entryHover.hovered && !tray.keyboardActive && row.enabledEntry) || row.keyed ? tray.ds.raised2 : "transparent"
    }

    Item {
      id: lead
      visible: !row.separator
      x: Style.space(37)
      anchors.verticalCenter: parent.verticalCenter
      width: 15
      height: 15

      SumiIcon {
        anchors.centerIn: parent
        visible: row.glyph !== "" || (row.checkable && row.entry.checkState === Qt.Checked)
        name: row.glyph !== "" ? row.glyph : "check"
        size: 14
        color: row.glyph !== "" ? tray.ds.ink2 : tray.ink
      }

      Image {
        anchors.fill: parent
        visible: !!row.entry && !row.checkable && String(row.entry.icon || "") !== ""
        fillMode: Image.PreserveAspectFit
        sourceSize.width: width * Screen.devicePixelRatio
        sourceSize.height: height * Screen.devicePixelRatio
        source: visible ? row.entry.icon : ""
      }
    }

    Text {
      visible: !row.separator
      anchors.left: lead.right
      anchors.leftMargin: Style.space(9)
      anchors.right: subGlyph.left
      anchors.rightMargin: Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: row.text
      elide: Text.ElideRight
      color: row.glyph !== "" ? tray.ds.ink2 : tray.ink
      font.family: tray.family
      font.pixelSize: 13 + tray.bump
    }

    SumiIcon {
      id: subGlyph
      anchors.right: parent.right
      anchors.rightMargin: Style.space(13)
      anchors.verticalCenter: parent.verticalCenter
      visible: !!row.entry && !row.separator && row.entry.hasChildren
      name: "chevron"
      size: 13
      color: tray.ds.ink3
    }

    HoverHandler {
      id: entryHover
      enabled: !row.separator && row.enabledEntry
      cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
      enabled: !row.separator && row.enabledEntry
      onTapped: row.activated()
    }
  }

  // A tray icon. Symbolic icons are painted in the ink, so they stay visible
  // on any theme; others keep their own colours.
  component TrayIcon: Item {
    id: iconRoot
    property var icon: ""
    readonly property bool symbolic: tray.iconIsSymbolic(icon)

    Image {
      id: iconImage
      anchors.fill: parent
      fillMode: Image.PreserveAspectFit
      sourceSize.width: Math.round(Math.min(width, height) * Screen.devicePixelRatio)
      sourceSize.height: Math.round(Math.min(width, height) * Screen.devicePixelRatio)
      source: String(iconRoot.icon || "")
      visible: !iconRoot.symbolic
      layer.enabled: iconRoot.symbolic
    }

    Rectangle {
      anchors.fill: iconImage
      color: tray.ink
      visible: iconRoot.symbolic
      layer.enabled: iconRoot.symbolic
      layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: iconImage
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
      }
    }
  }
}
