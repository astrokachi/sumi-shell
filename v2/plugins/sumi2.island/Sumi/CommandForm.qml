import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "CommandModel.js" as Model
import "Motion.js" as Motion
import "."

// The command centre: Omarchy's menu tree, drawn as one more list that hangs
// under the pill. It is the island's answer to the stock omarchy menu, so it
// reads the same JSONC files and evaluates the same `when` / `checked` /
// `disabled` guards; only the drawing is Sumi's.
Item {
  id: form

    required property var island
    property bool shown: false

    readonly property color ink: "#ffffff"
    readonly property color accent: Commons.Color.accent

    // The menu model, exactly as MenuModel.js expects it: a flat id map in
    // itemOrder. Provider and app rows are kept apart until the menu they
    // belong to is open, so a search never waits for a font enumeration.
    property var items: ({})
    property var itemOrder: []
    property var whenResults: ({})
    property var checkedResults: ({})
    property var disabledResults: ({})
    property var appRows: []
    property var providerRows: ({})
    property var providersLoaded: ({})
    property string providerMenu: ""
    property var defaultItems: []
    property var userItems: []
    property var suiteItems: []
    property bool defaultSettled: false
    property bool userSettled: false
    property string language: "en"
    property var menuCatalog: ({})

    property string activeMenu: "root"
    property var navStack: []
    property int selected: 0
    property string query: ""
    property var rows: []
    readonly property int rowCount: Math.max(1, rows.length)

    readonly property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
    readonly property string userMenuPath: Quickshell.env("HOME") + "/.config/omarchy/extensions/omarchy-menu.jsonc"
    readonly property string suiteMenuPath: (Quickshell.env("HOME") || "") + "/.config/omarchy/plugins/sumi.menu/sumi-menu.jsonc"
    readonly property string languagePath: Quickshell.env("OMARCHY_LANGUAGE_FILE") || ((Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/omarchy/language")

    function menuEntry(id) {
        return items[id] || null
    }

    function menuLabel(id) {
        const entry = menuEntry(id)
        return entry ? Model.labelFor(entry, checkedResults, disabledResults) : id
    }

    // Desktop apps are the one provider QML can enumerate itself. Keeping them
    // as menu rows means the search path treats them like every other command.
    function buildAppRows() {
        const out = []
        const apps = island.apps || []
        for (let i = 0; i < apps.length; i++) {
            const app = apps[i]
            out.push({
                id: "apps." + app.id,
                parent: "apps",
                kind: "app",
                icon: "",
                label: app.name,
                title: "",
                target: "",
                description: String(app.id || ""),
                action: "",
                provider: "",
                aliases: [],
                searchTerms: [],
                when: "",
                checked: "",
                disabled: "",
                order: i,
                app: app
            })
        }
        appRows = out
    }

    function providerSpec(name) {
        const specs = {
            "fonts": {
                script: "current=$(omarchy-font-current 2>/dev/null); omarchy-font-list 2>/dev/null | while read -r f; do [ -n \"$f\" ] || continue; printf '%s\\t%s\\t%s\\n' \"$f\" \"$f\" \"$current\"; done",
                actionFor: function(value) { return "omarchy-font-set " + Util.shellQuote(value) }
            },
            "languages": {
                script: "current=$(omarchy-language 2>/dev/null); omarchy-language list 2>/dev/null | while IFS=$'\\t' read -r name code english; do [ -n \"$code\" ] || continue; printf '%s\\t%s\\t%s\\t%s\\n' \"$name\" \"$code\" \"$current\" \"$english\"; done",
                actionFor: function(value) { return "omarchy-language " + Util.shellQuote(value) }
            },
            "power-profiles": {
                script: "current=$(powerprofilesctl get 2>/dev/null); omarchy-powerprofiles-list 2>/dev/null | while read -r p; do [ -n \"$p\" ] || continue; printf '%s\\t%s\\t%s\\n' \"$p\" \"$p\" \"$current\"; done",
                actionFor: function(value) { return "omarchy-powerprofiles-set autodetect " + Util.shellQuote(value) }
            }
        }
        return specs[name] || null
    }

    // A provider re-runs whenever its menu opens. The list it produces is a
    // fresh set of menu items rather than edits to the static tree, which is
    // what keeps a second visit from stacking a second copy of every font.
    function loadProvider(id) {
        const entry = menuEntry(id)
        if (!entry || !entry.provider) return

        if (entry.provider === "apps") {
            buildAppRows()
            const loaded = {}
            for (const key in providersLoaded) loaded[key] = providersLoaded[key]
            loaded[id] = true
            providersLoaded = loaded
            return
        }

        const spec = providerSpec(entry.provider)
        if (!spec) return
        providerMenu = id
        providerProc.collected = ""
        providerProc.command = ["bash", "-lc", spec.script]
        providerProc.running = false
        providerProc.running = true
    }

    function mergeProviderRows(menuId, providerName, raw) {
        const spec = providerSpec(providerName)
        if (!spec) return
        const out = []
        const taken = ({})
        const lines = String(raw || "").split("\n")
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim()
            if (!line) continue
            const parts = line.split("\t")
            const label = parts[0] || ""
            const value = parts[1] || parts[0] || ""
            const current = parts[2] || ""
            if (!label) continue
            let id = menuId + "." + Model.slugify(value)
            while (taken[id]) id += "-"
            taken[id] = true
            out.push({
                id: id,
                parent: menuId,
                kind: "action",
                icon: current === value ? "check" : "terminal",
                label: label,
                title: "",
                target: "",
                description: "",
                action: spec.actionFor(value),
                provider: "",
                aliases: [],
                searchTerms: parts[3] ? [parts[3]] : [],
                when: "",
                checked: "",
                disabled: "",
                order: i
            })
        }
        const next = {}
        for (const key in providerRows) next[key] = providerRows[key]
        next[menuId] = out
        providerRows = next
        const loaded = {}
        for (const key2 in providersLoaded) loaded[key2] = providersLoaded[key2]
        loaded[menuId] = true
        providersLoaded = loaded
    }

    function childrenOf(parentId) {
        if (providerRows[parentId]) return providerRows[parentId]

        if (parentId === "apps") {
            if (appRows.length === 0) buildAppRows()
            return appRows
        }

        const out = []
        for (let i = 0; i < itemOrder.length; i++) {
            const entry = menuEntry(itemOrder[i])
            if (!entry || entry.parent !== parentId) continue
            if (!Model.isVisible(items, itemOrder, whenResults, entry, 0)) continue
            out.push(entry)
        }
        return out
    }

    // Every entry a query can reach: the static tree, the app rows and any
    // provider rows already loaded. A menu entry is visible on its own terms;
    // provider and app rows are leaves and are always candidates.
    function searchPool() {
        const out = []
        for (let i = 0; i < itemOrder.length; i++) {
            const entry = menuEntry(itemOrder[i])
            if (!entry || entry.id === "root") continue
            if (!Model.isVisible(items, itemOrder, whenResults, entry, 0)) continue
            out.push(entry)
        }
        if (appRows.length === 0) buildAppRows()
        for (let j = 0; j < appRows.length; j++) out.push(appRows[j])
        for (const menuId in providerRows) {
            const rows = providerRows[menuId] || []
            for (let k = 0; k < rows.length; k++) out.push(rows[k])
        }
        return out
    }

    function detailFor(entry, searching) {
        if (!entry) return ""
        if (searching) return Model.parentPathFor(items, entry.id) || entry.description || ""
        if (entry.kind === "menu" || entry.kind === "link") {
            const count = entry.kind === "link"
                ? Model.childCount(items, itemOrder, entry.target || entry.id)
                : Model.childCount(items, itemOrder, entry.id)
            return entry.description || (count > 0 ? count + (count === 1 ? " action" : " actions") : "")
        }
        return entry.description || ""
    }

    function rowFor(entry, searching) {
        if (!entry) return null
        if (entry.id === "__back") {
            const parent = navStack.length ? navStack[navStack.length - 1] : "root"
            return { id: "__back", label: "Back", detail: menuLabel(parent), glyph: Motion.glyph.arrowLeft, back: true }
        }
        return {
            id: entry.id,
            label: Model.labelFor(entry, checkedResults, disabledResults),
            detail: detailFor(entry, searching),
            glyph: entry.icon === "check" ? Motion.glyph.check
                : entry.icon === "terminal" ? Motion.glyph.terminal
                : entry.icon ? "" : (entry.action ? Motion.glyph.terminal : Motion.glyph.chevronRight),
            iconFont: entry.iconFont || Motion.fontIcon,
            app: entry.app || null,
            action: entry.action || "",
            disabled: Model.isDisabled(disabledResults, entry),
            menu: entry.kind === "menu" || entry.kind === "link"
        }
    }

    function rebuild() {
        const needle = query.trim().toLowerCase()
        const out = []

        if (needle.length > 0) {
            const pool = searchPool()
            const scored = []
            for (let i = 0; i < pool.length; i++) {
                const entry = pool[i]
                if (!Model.matchesQuery(entry, needle, true, Model.searchTexts(entry))) continue
                scored.push({ entry: entry, score: Model.searchScore(items, entry, needle, Model.searchTexts(entry)) })
            }
            scored.sort(function(a, b) {
                if (a.score !== b.score) return a.score - b.score
                return Model.pathFor(items, a.entry.id).localeCompare(Model.pathFor(items, b.entry.id))
            })
            for (let j = 0; j < scored.length && j < Motion.maxRows; j++) {
                const row = rowFor(scored[j].entry, true)
                if (row) out.push(row)
            }
        } else {
            const kids = childrenOf(activeMenu)
            if (activeMenu !== "root" && navStack.length >= 0) {
                out.push(rowFor({ id: "__back" }, false))
            }
            for (let k = 0; k < kids.length && out.length <= Motion.maxRows; k++) {
                const row = rowFor(kids[k], false)
                if (row) out.push(row)
            }
        }

        rows = out.slice(0, Motion.maxRows)
        selected = Math.max(0, Math.min(selected, rows.length - 1))
    }

    function enterMenu(id) {
        const entry = menuEntry(id)
        if (!entry) return false
        const target = entry.kind === "link" ? entry.target : entry.id
        const route = Model.resolveRoute(items, itemOrder, target)
        if (!items[route]) return false

        navStack.push(activeMenu)
        activeMenu = route
        query = ""
        filter.text = ""
        selected = 0
        loadProvider(route)
        rebuild()
        return true
    }

    function activate() {
        const row = rows[selected]
        if (!row || row.disabled) return

        if (row.back) {
            activeMenu = navStack.length ? navStack.pop() : "root"
            query = ""
            filter.text = ""
            selected = 0
            rebuild()
            return
        }

        if (row.app) {
            island.launch(row.app)
            return
        }

        const entry = menuEntry(row.id)
        if (entry && entry.action) {
            Util.execDetached(entry.action)
            island.home()
            return
        }

        if (entry && (entry.kind === "menu" || entry.kind === "link")) enterMenu(row.id)
    }

    function move(delta) {
        if (rows.length === 0) return
        selected = (selected + delta + rows.length) % rows.length
    }

    // The menu only evaluates its guards while it is open; `onExited` assigns
    // the three maps in one go because in-place writes into a QML `var` map
    // occasionally land as undefined keys.
    function applyGuardAnswers() {
        const w = ({})
        const c = ({})
        const d = ({})
        for (const id in guardProc.answers) {
            const answer = guardProc.answers[id] || {}
            if (answer.w !== undefined) w[id] = answer.w
            if (answer.c !== undefined) c[id] = answer.c
            if (answer.d !== undefined) d[id] = answer.d
        }
        whenResults = w
        checkedResults = c
        disabledResults = d
        rebuild()
    }

    function mergeSources() {
        const translated = Model.applyTranslations(defaultItems, menuCatalog)
        const merged = Model.mergeMenuSources(translated, suiteItems.concat(userItems), menuCatalog.root ? menuCatalog.root.label : "")
        items = merged.items
        itemOrder = merged.itemOrder
        providerRows = ({})
        providersLoaded = ({})
        buildAppRows()
        rebuild()

        const script = Model.guardScript(items)
        guardProc.answers = ({})
        guardProc.command = ["bash", "-lc", script]
        guardProc.running = false
        guardProc.running = true
    }

    onShownChanged: {
        if (!shown) return
        selected = 0
        query = ""
        filter.text = ""
        activeMenu = "root"
        navStack = []
        rebuild()
        filter.forceActiveFocus()
        const script = Model.guardScript(items)
        guardProc.answers = ({})
        guardProc.command = ["bash", "-lc", script]
        guardProc.running = false
        guardProc.running = true
    }

    onIslandChanged: if (island) buildAppRows()

    Component.onCompleted: {
        defaultMenu.reload()
        userMenu.reload()
        suiteMenu.reload()
        languageFile.reload()
        menuCatalogFile.reload()
    }

    FileView {
        id: defaultMenu
        path: form.omarchyPath + "/default/omarchy/omarchy-menu.jsonc"
        watchChanges: true
        printErrors: false
        onLoaded: { form.defaultItems = Model.parseMenuJsonc(text()); form.defaultSettled = true; form.mergeSources() }
        onLoadFailed: { form.defaultItems = []; form.defaultSettled = true; form.mergeSources() }
        onFileChanged: reload()
    }

    FileView {
        id: userMenu
        path: form.userMenuPath
        watchChanges: true
        printErrors: false
        onLoaded: { form.userItems = Model.parseMenuJsonc(text()); form.userSettled = true; form.mergeSources() }
        onLoadFailed: { form.userItems = []; form.userSettled = true; form.mergeSources() }
        onFileChanged: reload()
    }

    FileView {
        id: suiteMenu
        path: form.suiteMenuPath
        watchChanges: true
        printErrors: false
        onLoaded: { form.suiteItems = Model.parseMenuJsonc(text()); form.mergeSources() }
        onLoadFailed: { form.suiteItems = []; form.mergeSources() }
        onFileChanged: reload()
    }

    FileView {
        id: languageFile
        path: form.languagePath
        printErrors: false
        onLoaded: {
            let code = String(text()).trim()
            if (!/^[a-z]{2,3}(-[A-Za-z]{2})?$/.test(code)) code = "en"
            if (form.language === code) return
            form.language = code
            menuCatalogFile.reload()
        }
        onLoadFailed: {
            if (form.language === "en") return
            form.language = "en"
            menuCatalogFile.reload()
        }
    }

    FileView {
        id: menuCatalogFile
        path: form.omarchyPath + "/default/i18n/" + form.language + "/menu.json"
        printErrors: false
        onLoaded: {
            try { form.menuCatalog = JSON.parse(text() || "{}") } catch (error) { form.menuCatalog = ({}) }
            form.mergeSources()
        }
        onLoadFailed: { form.menuCatalog = ({}); form.mergeSources() }
    }

    Process {
        id: guardProc
        property var answers: ({})

        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(":")
                if (parts.length < 3) return
                const id = parts[0]
                const tag = parts[1]
                const value = parts[2] === "1"
                const answer = guardProc.answers[id] || {}
                if (tag === "w") answer.w = value
                if (tag === "c") answer.c = value
                if (tag === "d") answer.d = value
                guardProc.answers[id] = answer
            }
        }

        onExited: form.applyGuardAnswers()
    }

    Process {
        id: providerProc
        property string collected: ""

        stdout: SplitParser {
            onRead: line => { providerProc.collected += line + "\n" }
        }

        onExited: {
            const id = form.providerMenu
            const entry = form.menuEntry(id)
            if (entry && entry.provider) form.mergeProviderRows(id, entry.provider, providerProc.collected)
            providerProc.collected = ""
            form.rebuild()
        }
    }

    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Motion.launchHeader + 1 + 8 + form.rowCount * Motion.rowHeight
            + Math.max(0, form.rowCount - 1) * Motion.rowGap + 10

        Text {
            id: leading

            anchors.left: parent.left
            anchors.leftMargin: Motion.formPad
            anchors.verticalCenter: headerText.verticalCenter
            text: Motion.glyph.search
            color: Qt.rgba(1, 1, 1, 0.38)
            font.family: Motion.fontIcon
            font.pixelSize: 15
            renderType: Text.NativeRendering
        }

        TextInput {
            id: filter

            anchors.left: leading.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: Motion.formPad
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

            Text {
                anchors.fill: parent
                anchors.leftMargin: 0
                verticalAlignment: Text.AlignVCenter
                visible: filter.text.length === 0
                text: form.activeMenu === "root" ? "Search commands…" : "Search " + form.menuLabel(form.activeMenu) + "…"
                color: Qt.rgba(1, 1, 1, 0.34)
                font.family: filter.font.family
                font.weight: filter.font.weight
                font.pixelSize: filter.font.pixelSize
                renderType: Text.NativeRendering
            }

            onTextChanged: {
                form.query = text
                form.selected = 0
                form.rebuild()
            }

            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    event.accepted = true
                    if (form.query) { form.query = ""; filter.text = ""; form.rebuild() }
                    else if (form.navStack.length) {
                        form.activeMenu = form.navStack.pop()
                        form.selected = 0
                        form.rebuild()
                    } else form.island.home()
                } else if (event.key === Qt.Key_Down) { form.move(1); event.accepted = true }
                else if (event.key === Qt.Key_Up) { form.move(-1); event.accepted = true }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { form.activate(); event.accepted = true }
                else if (event.key === Qt.Key_Backspace && !filter.text.length && form.navStack.length) {
                    event.accepted = true
                    form.activeMenu = form.navStack.pop()
                    form.selected = 0
                    form.rebuild()
                }
            }
        }

        Item {
            id: headerText
            anchors.left: parent.left
            anchors.right: parent.right
            y: 0
            height: Motion.launchHeader
        }

        Rectangle {
            id: rule

            anchors.top: headerText.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Qt.rgba(1, 1, 1, Motion.hairline)
        }

        Item {
            id: rowsHost

            anchors.top: rule.bottom
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right
            height: form.rowCount * Motion.rowHeight + Math.max(0, form.rowCount - 1) * Motion.rowGap

            Repeater {
                model: form.rows

                Rectangle {
                    id: row

                    y: index * (Motion.rowHeight + Motion.rowGap)
                    width: parent.width
                    height: Motion.rowHeight
                    radius: 12

                    property var item: modelData
                    property bool current: index === form.selected
                    readonly property bool disabled: item && item.disabled

                    color: current ? Motion.raised : hover.hovered ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
                    opacity: disabled ? 0.4 : 1

                    Behavior on color { ColorAnimation { duration: Motion.fadeIn } }

                    Rectangle {
                        visible: row.current && !row.disabled
                        width: 3
                        height: 18
                        radius: 1.5
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        color: form.accent
                    }

                    Rectangle {
                        id: tile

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
                            source: row.item.app && row.item.app.entry && row.item.app.entry.icon
                                ? Quickshell.iconPath(String(row.item.app.entry.icon), true) : ""
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: tileIcon.status !== Image.Ready
                            text: row.item.app ? String(row.item.label).charAt(0).toUpperCase() : (row.item.glyph || "")
                            color: row.current ? form.accent : Qt.rgba(1, 1, 1, Motion.inkQuiet)
                            font.family: Motion.fontIcon
                            font.pixelSize: row.item.app ? 13 : 15
                            font.weight: Font.Medium
                            renderType: Text.NativeRendering
                        }
                    }

                    Text {
                        id: label

                        anchors.left: tile.right
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        y: note.text === "" ? Math.round((row.height - height) / 2) : 9
                        text: row.item.label
                        color: form.ink
                        font.family: Motion.fontUi
                        font.pixelSize: 13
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
                        text: row.item.detail || ""
                        color: Qt.rgba(1, 1, 1, Motion.inkFaint)
                        font.family: Motion.fontUi
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        renderType: Text.NativeRendering
                    }

                    HoverHandler {
                        id: hover
                        onHoveredChanged: if (hovered) form.selected = index
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: { form.selected = index; form.activate() }
                    }
                }
            }
        }

        Rectangle {
            visible: form.rows.length === 0
            width: parent.width
            height: Motion.rowHeight
            y: Motion.launchHeader + 1 + 8
            radius: 12
            color: "transparent"

            Text {
                anchors.left: parent.left
                anchors.leftMargin: Motion.rowIconInset + Motion.rowIcon + 12
                anchors.verticalCenter: parent.verticalCenter
                text: form.query ? "Nothing matches" : "This menu is empty"
                color: Qt.rgba(1, 1, 1, Motion.inkQuiet)
                font.family: Motion.fontUi
                font.pixelSize: 13
                renderType: Text.NativeRendering
            }
        }
    }
}
