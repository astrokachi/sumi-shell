import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "Motion.js" as Motion
import "."

// One list form, wearing two hats: the launcher and the theme switcher. They
// differ only in what the rows are and what activating one does, so they share
// a shape, a header and a keyboard — which is also why morphing between them
// is a single continuous resize.
Item {
  id: form

    required property var island

    // "launch" | "theme"
    required property string mode
    property bool shown: false
    property int selected: 0
    property string filter: ""

    readonly property color ink: "#ffffff"
    readonly property color accent: Commons.Color.accent

    // The theme form opens on a search field in the reference, not on a title,
    // so the placeholder says what typing does; the count opposite says how
    // much of the list the card can reach.
    readonly property string heading: mode === "theme" ? "Search themes…" : "Search"
    readonly property string leadingGlyph: Motion.glyph.search

    // The rows this form is showing right now; the surface sizes the capsule
    // from `rowCount`, so a list that shrinks as you type is a capsule that
    // shrinks as you type.
    readonly property var items: {
        var needle = mode === "launch" ? "" : filter.trim().toLowerCase()
        var out = []

        if (mode === "theme") {
            for (var j = 0; j < island.themes.length; j++) {
                var theme = island.themes[j]
                if (needle && theme.toLowerCase().indexOf(needle) < 0) continue
                out.push({ key: theme, label: theme, note: "", theme: theme })
            }
            return out
        }

        var results = island.results
        for (var k = 0; k < results.length; k++) {
            var result = results[k]
            out.push({
                key: result.id,
                label: result.label,
                note: result.note || "",
                icon: result.icon || "",
                glyph: result.kind === "action" || result.kind === "file" ? Motion.glyph.terminal : "",
                app: result.app || null,
                action: result.action || "",
                path: result.path || ""
            })
        }
        return out
    }

    // The card holds six rows; rowCount is the viewport, items is the whole
    // list, so the surface sizes from the six and the rest scroll.
    readonly property int rowCount: Math.max(1, Math.min(Motion.maxRows, items.length))
    readonly property bool heroMode: mode === "theme" && items.length > 1
    // A real palette is not in the theme model, so the dots use the shell's
    // own hues: decoration that never claims to be a theme's colours.
    readonly property var palette: [Commons.Color.accent, "#f5c2e7", "#a6e3a1", "#f9e2af", "#89b4fa", "#94e2d5"]

    // The hero takes two shares of the row pitch; everything after it starts
    // on the ordinary pitch, so adding a row needs no second offset.
    function rowTop(index) {
        if (!heroMode) return index * Motion.themeRowHeight
        return index === 0 ? 0 : 2 * Motion.themeRowHeight + (index - 1) * (Motion.themeRowHeight + Motion.themeRowGap)
    }

    // The theme model carries names only, so the wallpaper map is filled
    // once from the theme and background folders. A theme with no file keeps
    // its palette dots rather than borrowing another theme's picture.
    property var wallpapers: ({})

    function themePreview(name) {
        if (!name) return ""
        return form.wallpapers[name.toLowerCase().replace(/\s+/g, "-")] || ""
    }

    Process {
        id: wallpaperScan

        // One scan for the whole list: a process per row would make opening
        // the card cost as many forks as there are themes.
        command: ["sh", "-c", [
            "root=\"$HOME/.config/omarchy\"",
            "for d in \"$root/backgrounds\"/*; do",
            "[ -d \"$d\" ] || continue",
            "f=$(find \"$d\" -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.png' -o -iname '*.webp' \\) | head -n 1)",
            "[ -n \"$f\" ] && printf '%s\\t%s\\n' \"$(basename \"$d\")\" \"$f\"",
            "done",
            "for d in \"$root/themes\"/*/backgrounds; do",
            "[ -d \"$d\" ] || continue",
            "f=$(find \"$d\" -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.png' -o -iname '*.webp' \\) | head -n 1)",
            "[ -n \"$f\" ] && printf '%s\\t%s\\n' \"$(basename \"$(dirname \"$d\")\")\" \"$f\"",
            "done"
        ].join("; ")]

        onStdoutChanged: {
            var found = {}
            var lines = stdout.trim().split("\n")
            for (var i = 0; i < lines.length; i++) {
                var pair = lines[i].split("\t")
                if (pair.length === 2 && pair[1]) found[pair[0]] = "file://" + pair[1]
            }
            form.wallpapers = found
        }

        Component.onCompleted: running = true
    }

    onShownChanged: {
        if (shown) {
            if (rowsHost) rowsHost.contentY = 0
            focusTimer.restart()
        } else { selected = 0; filter = ""; input.text = "" }
    }

    onModeChanged: {
        selected = 0
        filter = ""
    }

    onItemsChanged: {
        if (selected > items.length - 1) selected = Math.max(0, items.length - 1)
        // A new filter is a new list: scrolling stays with the old one.
        if (rowsHost) rowsHost.contentY = 0
    }

    // Keep the keyboard's row inside the six-row viewport, counting the
    // hero's double height so the first theme is not half scrolled off.
    function ensureSelectedVisible() {
        if (!rowsHost) return
        var top = rowTop(selected)
        var bottom = top + (heroMode && selected === 0 ? Motion.themeRowHeight * 2
            : mode === "theme" ? Motion.themeRowHeight : Motion.rowHeight)
        if (top < rowsHost.contentY) rowsHost.contentY = top
        else if (bottom > rowsHost.contentY + rowsHost.height) {
            rowsHost.contentY = Math.min(bottom - rowsHost.height,
                Math.max(0, rowsHost.contentHeight - rowsHost.height))
        }
    }

    function move(step) {
        if (items.length === 0) return
        selected = (selected + step + items.length) % items.length
        ensureSelectedVisible()
    }

    function activate() {
        var item = items[selected]
        if (!item) return
        if (mode === "theme") { island.applyTheme(item.theme); return }
        if (item.action) { Util.execDetached(item.action); island.home(); return }
        if (item.path) { Util.execDetached("xdg-open " + Util.shellQuote(item.path)); island.home(); return }
        island.launch(item.app)
    }

    Timer {
        id: focusTimer
        interval: 30
        onTriggered: {
            input.forceActiveFocus()
            // Keep the caret at the end after the reset above.
            input.cursorPosition = input.text.length
        }
    }

    // ---- header -----------------------------------------------------------

    Text {
        id: leading

        anchors.left: parent.left
        anchors.leftMargin: Motion.formPad
        anchors.verticalCenter: headerText.verticalCenter
        // A palette glyph beside "Search themes…" would promise the wrong
        // thing; the theme header draws the magnifier below instead.
        visible: form.mode !== "theme"
        text: form.leadingGlyph
        color: Qt.rgba(1, 1, 1, 0.38)
        font.family: Motion.fontIcon
        font.pixelSize: 15
        renderType: Text.NativeRendering
    }

    Text {
        id: themeGlyph

        anchors.left: parent.left
        anchors.leftMargin: Motion.formPad
        anchors.verticalCenter: headerText.verticalCenter
        visible: form.mode === "theme"
        text: Motion.glyph.search
        color: Qt.rgba(1, 1, 1, 0.44)
        font.family: Motion.fontIcon
        font.pixelSize: Motion.themeGlyphSize
        renderType: Text.NativeRendering
    }

    TextInput {
        id: input

        anchors.left: form.mode === "theme" ? themeGlyph.right : leading.right
        anchors.leftMargin: form.mode === "theme" ? Motion.themeGlyphGap : 12
        anchors.right: hint.left
        anchors.rightMargin: 12
        anchors.verticalCenter: headerText.verticalCenter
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
        // The launch filter lives on the island so the surface can size from
        // it; the other two forms filter here.
        onTextChanged: {
            if (form.mode === "launch") form.island.query = text
            else form.filter = text
            form.selected = 0
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text.length === 0
            text: form.heading
            color: Qt.rgba(1, 1, 1, form.mode === "theme" ? Motion.themePlaceholderInk : 0.34)
            font.family: input.font.family
            font.weight: input.font.weight
            // The reference sets the placeholder a touch below the typed
            // text's size; only the theme form changes it.
            font.pixelSize: form.mode === "theme" ? Motion.themePlaceholderSize : input.font.pixelSize
            renderType: Text.NativeRendering
        }

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) { form.island.home(); event.accepted = true }
            else if (event.key === Qt.Key_Down) { form.move(1); event.accepted = true }
            else if (event.key === Qt.Key_Up) { form.move(-1); event.accepted = true }
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { form.activate(); event.accepted = true }
        }
    }

    // A quiet keycap so the way out is never a guess. The theme list wears
    // the reference's counter instead: escape needs no keycap, and how many
    // of the themes this card can reach is what a keyboard cannot tell you.
    Rectangle {
        id: hint

        anchors.right: parent.right
        anchors.rightMargin: Motion.formPad
        anchors.verticalCenter: headerText.verticalCenter
        height: 20
        // No keycap padding in theme mode: the counter's own width puts its
        // ink on the same right edge as the palette dots below.
        width: hintText.implicitWidth + (form.mode === "theme" ? 0 : 14)
        radius: 6
        color: form.mode === "theme" ? "transparent" : Qt.rgba(1, 1, 1, 0.08)

        Text {
            id: hintText
            anchors.centerIn: parent
            text: form.mode === "theme" ? form.items.length + "/" + form.island.themes.length : "esc"
            color: Qt.rgba(1, 1, 1, form.mode === "theme" ? Motion.themeCounterInk : 0.42)
            font.family: Motion.fontUi
            font.pixelSize: form.mode === "theme" ? Motion.themeCounterSize : 10
            renderType: Text.NativeRendering
        }
    }

    // Invisible, just the reference line the header centres on.
    Item {
        id: headerText
        anchors.left: parent.left
        anchors.right: parent.right
        y: 0
        height: form.mode === "theme" ? Motion.themeHeader : Motion.launchHeader
    }

    // Where the pill ends. One hairline, edge to edge, is what makes the
    // header read as the pill and everything after it as the card that
    // dropped out of it.
    Rectangle {
        id: rule

        anchors.top: headerText.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        color: Qt.rgba(1, 1, 1, Motion.hairline)
    }

    // ---- rows -------------------------------------------------------------

    // One component serves both lists. Theme mode drops the icon tile and
    // gives the first row the reference's hero treatment.

    Flickable {
        id: rowsHost

        anchors.top: rule.bottom
        anchors.leftMargin: form.mode === "theme" ? Motion.themePad : 0
        anchors.rightMargin: form.mode === "theme" ? Motion.themePad : 0
        anchors.left: parent.left
        anchors.right: parent.right
        // Six rows is the window; every row past it is laid out and scrolls.
        height: form.rowCount * Motion.themeRowHeight + (form.heroMode ? Motion.themeRowHeight : 0)
            + Math.max(0, form.rowCount - 1) * Motion.themeRowGap
        contentWidth: width
        contentHeight: form.items.length * Motion.themeRowHeight + (form.heroMode ? Motion.themeRowHeight : 0)
            + Math.max(0, form.items.length - 1) * Motion.themeRowGap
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

        Repeater {
            model: form.items

            Rectangle {
                y: form.rowTop(index)
                id: row

                property var item: modelData
                property int itemIndex: index

                readonly property bool current: index === form.selected
                readonly property bool themeMode: form.mode === "theme"
                readonly property bool hero: themeMode && index === 0 && form.heroMode
                // Selection and the applied theme are different things, so one
                // never hides the other.
                readonly property bool applied: themeMode && String(modelData.theme || "") === String(form.island.theme)

                // The applied theme wears its accent; the keyboard keeps the
                // plain raised grey. A hero that is neither stays on black:
                // at twice the height, a grey slab would shout.
                readonly property color wash: row.applied
                    ? Qt.rgba(form.accent.r, form.accent.g, form.accent.b, 0.10)
                    : row.current ? Motion.raised
                    : hover.hovered ? Qt.rgba(1, 1, 1, 0.04) : "transparent"

                readonly property int pad: Motion.themeLabelLead
                // The hero's dots sit just under its label; a short row's dots
                // share the label's centre line.
                readonly property int dotsY: hero ? height - 28 - Motion.themeDot : Math.round((height - Motion.themeDot) / 2)
                readonly property bool hasArt: wallpaper.status === Image.Ready

                width: parent.width
                height: hero ? Motion.themeRowHeight * 2 : (themeMode ? Motion.themeRowHeight : Motion.rowHeight)
                radius: themeMode ? Motion.themeRowRadius : 12
                color: row.wash
                clip: hero

                Behavior on color { ColorAnimation { duration: Motion.fadeIn } }

                // Always mounted: decoding while the hero is off-screen keeps
                // the first theme row from appearing empty for a frame.
                Image {
                    id: wallpaper

                    visible: row.hero && row.hasArt
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Motion.themeArt
                    asynchronous: true
                    cache: true
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    source: form.themePreview(String(row.item.theme || ""))
                }

                // A short sage bar tucked against the row's leading edge: the
                // only saturated thing on the surface, so where the keyboard is
                // costs no reading at all.
                Rectangle {
                    visible: row.current && !row.hero && !row.themeMode
                    width: 3
                    height: 18
                    radius: 1.5
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    color: form.accent
                }

                // The launcher's icon tile. A theme has an accent, not an icon,
                // so a theme row opens straight onto its name.
                Rectangle {
                    id: tile

                    visible: !row.themeMode
                    width: Motion.rowIcon
                    height: width
                    radius: 9
                    x: Motion.rowIconInset
                    anchors.verticalCenter: parent.verticalCenter
                    color: row.current ? Qt.rgba(form.accent.r, form.accent.g, form.accent.b, 0.18) : Motion.raisedQuiet

                    Image {
                        id: tileIcon

                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        sourceSize.width: 36
                        sourceSize.height: 36
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: status === Image.Ready
                        source: row.item.icon ? Quickshell.iconPath(String(row.item.icon), true) : ""
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: tileIcon.status !== Image.Ready
                        text: row.item.glyph ? row.item.glyph : String(row.item.label).charAt(0).toUpperCase()
                        color: row.current ? form.accent : Qt.rgba(1, 1, 1, Motion.inkQuiet)
                        font.family: Motion.fontIcon
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }
                }

                Text {
                    id: label

                    anchors.left: row.themeMode ? parent.left : tile.right
                    anchors.leftMargin: row.themeMode ? (row.hero ? row.pad : row.pad + 20) : 12
                    anchors.right: row.themeMode && row.hero && row.hasArt ? wallpaper.left : parent.right
                    anchors.rightMargin: row.themeMode ? row.pad : 12
                    // Centred when the row has no second line, lifted to the top
                    // when it does, so a one-line list never looks like it lost
                    // its subtitle.
                    y: row.hero ? 14 : note.text === "" ? Math.round((row.height - height) / 2) : 9
                    text: row.item.label
                    color: row.themeMode ? Qt.rgba(1, 1, 1, Motion.themeLabelInk) : form.ink
                    font.family: Motion.fontUi
                    font.pixelSize: row.themeMode ? Motion.themeLabelSize : 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                Text {
                    id: note

                    visible: text !== ""
                    anchors.left: tile.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    y: 26
                    text: row.item.note || ""
                    color: Qt.rgba(1, 1, 1, Motion.inkFaint)
                    font.family: Motion.fontUi
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    renderType: Text.NativeRendering
                }

                // The palette, right-aligned on the label line; the hero stacks
                // it under its name instead.
                Row {
                    id: rowDots

                    visible: row.themeMode && !row.applied && !row.hero
                    spacing: Motion.themeDotPitch - Motion.themeDot
                    anchors.right: parent.right
                    anchors.rightMargin: row.pad
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: form.palette

                        Rectangle {
                            width: Motion.themeDot
                            height: width
                            radius: width / 2
                            color: form.palette[index]
                        }
                    }
                }

                Row {
                    id: heroDots

                    visible: row.themeMode && !row.applied && row.hero && !row.hasArt
                    spacing: Motion.themeDotPitch - Motion.themeDot
                    anchors.left: parent.left
                    anchors.leftMargin: row.pad
                    anchors.top: parent.top
                    anchors.topMargin: row.dotsY

                    Repeater {
                        model: form.palette

                        Rectangle {
                            width: Motion.themeDot
                            height: width
                            radius: width / 2
                            color: form.palette[index]
                        }
                    }
                }

                // Every short row opens with the filled pip the reference puts before
                // the theme name.
                Rectangle {
                    visible: row.themeMode && !row.hero
                    width: Motion.themeDot
                    height: width
                    radius: width / 2
                    x: row.pad
                    anchors.verticalCenter: parent.verticalCenter
                    color: row.applied ? form.accent : Qt.rgba(1, 1, 1, 0.55)
                }


                // The applied theme is marked with one filled pip, so selection
                // and the running theme never hide one another.
                Text {
                    id: pip

                    visible: row.themeMode && row.applied
                    anchors.verticalCenter: row.hero ? heroDots.verticalCenter : parent.verticalCenter
                    anchors.left: row.hero ? parent.left : undefined
                    anchors.leftMargin: row.pad
                    anchors.right: row.hero ? undefined : parent.right
                    anchors.rightMargin: row.pad
                    text: "●"
                    color: form.accent
                    font.family: Motion.fontUi
                    font.pixelSize: Motion.themeDotGlyphSize
                    renderType: Text.NativeRendering
                }

                // The hairline under the hero runs the card's full width.
                Rectangle {
                    visible: row.hero
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: Qt.rgba(1, 1, 1, Motion.hairline)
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

        // Nothing matched: the capsule still has to hold something, and an
        // empty list looks like a bug.
        Rectangle {
            visible: form.items.length === 0
            width: parent.width
            height: form.mode === "theme" ? Motion.themeRowHeight : Motion.rowHeight
            y: Motion.themeTopInset
            radius: form.mode === "theme" ? Motion.themeRowRadius : 12
            color: "transparent"

            Text {
                anchors.left: parent.left
                anchors.leftMargin: form.mode === "theme" ? Motion.themeLabelLead : Motion.rowIconInset + Motion.rowIcon + 12
                anchors.verticalCenter: parent.verticalCenter
                text: form.mode === "theme" ? "No themes match" : "No apps match"
                color: Qt.rgba(1, 1, 1, Motion.inkQuiet)
                font.family: Motion.fontUi
                font.pixelSize: 13
                renderType: Text.NativeRendering
            }
        }
    }
}
