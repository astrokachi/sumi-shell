import qs.Commons
import qs.Commons as Commons
import QtQuick
import "Motion.js" as Motion
import "."

// The clipboard is the launcher's list form fed by Omarchy's live history.
// Keeping the band, the rows and the keys here lets the island swap only the
// form type: sizing and the morph stay with the surface.
Item {
  id: form

  required property var island

  // Accepted so a call site that still says `mode: "clipboard"` needs no edit.
  property string mode: "clipboard"
  property bool shown: false
  property int selected: 0
  property string filter: ""

  readonly property color ink: "#ffffff"
  readonly property color accent: Commons.Color.accent

  // Geometry the launcher and theme tokens do not cover yet.
  readonly property int rowRadius: 16
  readonly property int thumbSize: 34
  readonly property int thumbRadius: 10

  // restore() takes a position in entries, so filtering narrows the rows
  // without renumbering them: selected stays a source index, not a row index.
  readonly property int totalCount: ClipboardStore.entries.length
  readonly property var items: {
    var needle = filter.trim().toLowerCase()
    var out = []
    var all = ClipboardStore.entries
    for (var i = 0; i < all.length; i++) {
      var entry = all[i]
      if (!entry) continue
      var label = String(entry.label || "")
      if (needle && label.toLowerCase().indexOf(needle) < 0) continue
      out.push({ index: i, entry: entry, label: label })
    }
    return out
  }
  // IslandSurface sizes the capsule from this, so a shrinking filter
  // shrinks the card with it.
  // The card holds six rows; everything past them stays in items and scrolls.
  readonly property int rowCount: Math.max(1, Math.min(Motion.maxRows, items.length))

  // The keyboard can walk past the six visible rows, so bring the selected
  // one back into the viewport after each step.
  function ensureSelectedVisible() {
    if (!rowsHost) return
    var pos = 0
    for (var i = 0; i < items.length; i++) {
      if (items[i].index === form.selected) { pos = i; break }
    }
    var top = pos * (Motion.rowHeight + Motion.rowGap)
    var bottom = top + Motion.rowHeight
    if (top < rowsHost.contentY) rowsHost.contentY = top
    else if (bottom > rowsHost.contentY + rowsHost.height) {
      rowsHost.contentY = Math.min(bottom - rowsHost.height,
        Math.max(0, rowsHost.contentHeight - rowsHost.height))
    }
  }

  function move(step) {
    if (items.length === 0) return
    var pos = 0
    for (var i = 0; i < items.length; i++) {
      if (items[i].index === form.selected) { pos = i; break }
    }
    selected = items[(pos + step + items.length) % items.length].index
    ensureSelectedVisible()
  }

  function activate() {
    if (form.selected < 0) return
    ClipboardStore.restore(form.selected)
    form.island.home()
  }

  onShownChanged: {
    if (shown) {
      if (rowsHost) rowsHost.contentY = 0
      // The watcher normally keeps the store fresh; opening can still
      // race a rewrite of the history file.
      ClipboardStore.refresh()
      focusTimer.restart()
    } else {
      selected = 0
      filter = ""
      input.text = ""
    }
  }

  onFilterChanged: {
    selected = items.length ? items[0].index : -1
    // A new filter is a new list: scrolling stays with the old one.
    if (rowsHost) rowsHost.contentY = 0
  }

  onItemsChanged: {
    var found = false
    for (var i = 0; i < items.length; i++) {
      if (items[i].index === form.selected) { found = true; break }
    }
    if (!found) selected = items.length ? items[0].index : -1
  }

  Timer {
    id: focusTimer
    interval: 30
    onTriggered: {
      input.forceActiveFocus()
      // Keep the caret at the end after the reset on close.
      input.cursorPosition = input.text.length
    }
  }

  // The capsule already paints the black surface; the band only carries
  // the search field and its count, then one rule parts it from the rows.
  Item {
    id: header
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    height: Motion.launchHeader
  }

  Text {
    id: searchGlyph

    anchors.left: parent.left
    anchors.leftMargin: Motion.formPad
    anchors.verticalCenter: header.verticalCenter
    text: Motion.glyph.search
    color: Qt.rgba(1, 1, 1, Motion.themeCounterInk)
    font.family: Motion.fontIcon
    font.pixelSize: Motion.themeGlyphSize
    renderType: Text.NativeRendering
  }

  TextInput {
    id: input

    anchors.left: searchGlyph.right
    anchors.leftMargin: Motion.themeGlyphGap
    anchors.right: counter.left
    anchors.rightMargin: 12
    anchors.verticalCenter: header.verticalCenter
    height: Motion.launchHeader
    verticalAlignment: TextInput.AlignVCenter
    color: form.ink
    selectionColor: form.accent
    selectedTextColor: "#000000"
    font.family: Motion.fontUi
    font.pixelSize: Motion.fontSize
    font.weight: Font.Medium
    renderType: Text.NativeRendering
    focus: form.shown
    clip: true

    onTextChanged: form.filter = text

    Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: input.text.length === 0
      text: "Search clipboard..."
      color: Qt.rgba(1, 1, 1, Motion.themePlaceholderInk)
      font.family: input.font.family
      font.pixelSize: Motion.themePlaceholderSize
      font.weight: input.font.weight
      renderType: Text.NativeRendering
    }

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) { form.island.home(); event.accepted = true }
      else if (event.key === Qt.Key_Down) { form.move(1); event.accepted = true }
      else if (event.key === Qt.Key_Up) { form.move(-1); event.accepted = true }
      else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { form.activate(); event.accepted = true }
    }
  }

  Text {
    id: counter

    anchors.right: parent.right
    anchors.rightMargin: Motion.formPad
    anchors.verticalCenter: header.verticalCenter
    text: form.items.length + "/" + form.totalCount
    color: Qt.rgba(1, 1, 1, Motion.themeCounterInk)
    font.family: Motion.fontUi
    font.pixelSize: Motion.themeCounterSize
    renderType: Text.NativeRendering
  }

  Rectangle {
    id: rule

    anchors.top: header.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    height: 1
    color: Qt.rgba(1, 1, 1, Motion.hairline)
  }

  // Six rows are visible at once; the history is longer than that, so the
  // column lives in a flickable window rather than in a fixed-height item.
  Flickable {
    id: rowsHost

    anchors.top: rule.bottom
    anchors.topMargin: Motion.themeRuleGap
    anchors.left: parent.left
    anchors.right: parent.right
    height: form.rowCount * Motion.rowHeight + (form.rowCount - 1) * Motion.rowGap
    contentWidth: width
    contentHeight: form.items.length * Motion.rowHeight + Math.max(0, form.items.length - 1) * Motion.rowGap
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    clip: true

    WheelHandler {
      onWheel: function(event) {
        var step = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 2
        rowsHost.contentY = Math.max(0, Math.min(rowsHost.contentHeight - rowsHost.height,
          rowsHost.contentY - step))
        event.accepted = true
      }
    }

    Column {
      anchors.left: parent.left
      anchors.right: parent.right
      spacing: Motion.rowGap

      Repeater {
        model: form.items

        Rectangle {
          id: row

          property int itemIndex: modelData.index
          readonly property var entry: modelData.entry
          readonly property bool current: row.itemIndex === form.selected
          readonly property bool imageEntry: entry.type === "image"
          readonly property color wash: row.current
          ? Motion.raised
          : hover.hovered ? Qt.rgba(1, 1, 1, 0.04) : "transparent"

          width: parent.width
          height: Motion.rowHeight
          radius: form.rowRadius
          color: row.wash

          Behavior on color { ColorAnimation { duration: Motion.fadeIn } }

          // The same small sage mark the launcher uses: selection costs
          // one sliver, not a coloured slab across the whole row.
          Rectangle {
            visible: row.current
            width: 3
            height: 18
            radius: 1.5
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            color: form.accent
          }

          Rectangle {
            id: tile

            width: form.thumbSize
            height: form.thumbSize
            radius: form.thumbRadius
            x: Motion.rowIconInset
            anchors.verticalCenter: parent.verticalCenter
            // An image tile stays neutral until a thumbnail really decodes,
            // so a stale path cannot look like a loaded preview.
            color: row.imageEntry ? Motion.raisedQuiet
            : row.current ? Qt.rgba(form.accent.r, form.accent.g, form.accent.b, 0.18)
            : Motion.raisedQuiet
            clip: true

            Image {
              id: thumb

              anchors.fill: parent
              visible: status === Image.Ready
              asynchronous: true
              cache: true
              fillMode: Image.PreserveAspectCrop
              smooth: true
              source: row.imageEntry ? "file://" + String(row.entry.path || "") : ""
            }

            Text {
              anchors.centerIn: parent
              visible: !row.imageEntry && thumb.status !== Image.Ready
              text: Motion.glyph.clipboard
              color: row.current ? form.accent : Qt.rgba(1, 1, 1, Motion.inkQuiet)
              font.family: Motion.fontIcon
              font.pixelSize: 15
              renderType: Text.NativeRendering
            }
          }

          Text {
            anchors.left: tile.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: row.entry.label
            color: form.ink
            font.family: Motion.fontUi
            font.pixelSize: Motion.fontSize
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            renderType: Text.NativeRendering
          }

          HoverHandler {
            id: hover
            onHoveredChanged: if (hovered) form.selected = row.itemIndex
          }

          MouseArea {
            anchors.fill: parent
            onClicked: { form.selected = row.itemIndex; form.activate() }
          }
        }
      }
    }

    // Nothing matched still has to hold the capsule's one row.
    Rectangle {
      visible: form.items.length === 0
      width: parent.width
      height: Motion.rowHeight
      radius: form.rowRadius
      color: "transparent"

      Text {
        anchors.left: parent.left
        anchors.leftMargin: Motion.rowIconInset + form.thumbSize + 12
        anchors.verticalCenter: parent.verticalCenter
        text: form.totalCount === 0 ? "Nothing copied yet" : "No clips match"
        color: Qt.rgba(1, 1, 1, Motion.inkQuiet)
        font.family: Motion.fontUi
        font.pixelSize: Motion.fontSize
        renderType: Text.NativeRendering
      }
    }
  }
}
