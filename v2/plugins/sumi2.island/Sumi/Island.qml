import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Commons
import "Motion.js" as Motion
import "."

// Sumi v2: the island.
//
// One black capsule at the top of the screen, and every surface in the shell
// is that same capsule wearing a different shape. It does not open panels
// beside itself: it morphs. The clock alone at rest; resting the pointer on
// it springs the capsule wider into its own menu, with the clock and the week
// in one wing and six destinations in the other. Those destinations, and the
// launcher, the clipboard, the control centre, the player, the power menu and
// the theme switcher, are all sizes the one shape grows into.
//
// This is the bar plugin: it owns its own windows (one per screen) and
// answers `omarchy-shell sumi2.island ...` and `omarchy-shell osd ...`.
Item {
  id: root

  // Injected by the shell (only declared properties are set).
  property string omarchyPath: ""
  property var shell: null
  property var manifest: null
  property var barWidgetRegistry: null
  property var pluginRegistry: null
  property var barConfig: ({})

  // ---- which shape the island is wearing -----------------------------------

  // "idle" | "menu" | "launch" | "clipboard" | "control" | "media" | "power" | "theme" | "command"
  property string form: "idle"

  // Pinned: opened by a click or a keybind, so it stays when the pointer
  // leaves. Unpinned: opened by hovering, so it morphs home when it leaves.
  property bool pinned: false
  // Held down: the menu stays open until the pointer is released. It is the
  // same capsule, split into its two wings, not two shapes beside it.
  property bool split: false
  property bool stripOpen: true
  property string query: ""
  property int selected: 0

  // The on-screen display rides on top of whatever else is showing — the
  // capsule takes its shape for a moment, then hands it back.
  property bool osdActive: false
  property string osdIcon: ""
  property string osdMessage: ""
  property string osdText: ""
  property real osdValue: -1
  property int osdDuration: Motion.osdDuration

  readonly property string shownForm: osdActive ? "osd" : form
  readonly property bool open: form !== "idle"
  readonly property bool wantsKeys: form === "launch" || form === "clipboard" || form === "command"

  // The screen the island is on: the focused one, so a keybind morphs the
  // capsule where the user is looking.
  property var activeScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

  function focusScreen() {
    var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    for (var i = 0; i < Quickshell.screens.length; i++) {
      if (Quickshell.screens[i].name === name) { activeScreen = Quickshell.screens[i]; return }
    }
    if (!activeScreen && Quickshell.screens.length > 0) activeScreen = Quickshell.screens[0]
  }

  // ---- morphing ------------------------------------------------------------

  function morphTo(next) {
    if (form === next) return
    focusScreen()
    form = next
    split = false
    selected = 0
    if (next !== "launch" && next !== "clipboard") query = ""
    if (next === "clipboard") loadClips()
    if (next === "theme") loadThemes()
  }

  // A hover ended: morph home unless something pinned it.
  function morphHome() {
    if (pinned || split) return
    home()
  }

  function home() {
    form = "idle"
    pinned = false
    split = false
    query = ""
    selected = 0
  }

  function toggleForm(next) {
    focusScreen()
    if (form === next && pinned) { home(); return }
    form = next
    pinned = true
    split = false
    selected = 0
    if (next !== "launch" && next !== "clipboard") query = ""
    if (next === "clipboard") loadClips()
    if (next === "theme") loadThemes()
  }

  function toggleStrip() {
    stripOpen = !stripOpen
  }

  function toggleSplit() {
    focusScreen()
    if (split) { split = false; home(); return }
    form = "menu"
    pinned = false
    split = true
  }

  // The pointer came up. The menu stays while the pointer is still on the
  // shape, and the surface restarts its leave timer if it is not.
  function releaseSplit() {
    split = false
  }

  // ---- launcher ------------------------------------------------------------

  readonly property var apps: {
    var values = DesktopEntries.applications.values
    var out = []
    var seen = {}
    for (var i = 0; i < values.length; i++) {
      var entry = values[i]
      if (!entry || entry.noDisplay || !entry.id || seen[entry.id]) continue
      seen[entry.id] = true
      out.push({ id: String(entry.id), name: String(entry.name || entry.id), entry: entry })
    }
    out.sort(function(a, b) { return a.name.localeCompare(b.name) })
    return out
  }

  // The launcher is not only applications. The old one also surfaced a dozen
  // whole-shell actions by name and whatever file `fd` could find, so the same
  // query still reaches "night light" or a document, not just an installed app.
  readonly property var actionCatalog: [
    { title: "Set Theme", note: "Style", run: "omarchy-shell sumi2.island theme" },
    { title: "Change Background", note: "Style", run: "omarchy-shell shell summon omarchy.menu '{\"menu\":\"style.background\"}'" },
    { title: "Take Screenshot", note: "Capture", run: "omarchy-capture-screenshot" },
    { title: "Record Screen", note: "Capture", run: "omarchy-shell shell summon omarchy.menu '{\"menu\":\"trigger.capture.screenrecord\"}'" },
    { title: "Toggle Night Light", note: "Display", run: "omarchy toggle nightlight" },
    { title: "Control Center", note: "System", run: "omarchy-shell sumi2.island control" },
    { title: "Clipboard History", note: "System", run: "omarchy-shell sumi2.island clipboard" },
    { title: "Emoji", note: "System", run: "omarchy-shell shell toggle omarchy.emojis '{}'" },
    { title: "Keybindings", note: "Learn", run: "omarchy-menu-keybindings" },
    { title: "Lock Screen", note: "System", run: "omarchy-system-lock" },
    { title: "Restart", note: "System", run: "omarchy-shell sumi2.island power" },
    { title: "Shut Down", note: "System", run: "omarchy-shell sumi2.island power" }
  ]

  readonly property string needle: query.trim().toLowerCase()

  property var fileHits: []
  property string fileNeedle: ""

  // Letters of the query in order, anywhere in the text. The closer together
  // they sit, the higher the row ranks, which is what lets "te" find Terminal
  // without "t" matching every application on the machine.
  function score(text) {
    var t = String(text || "").toLowerCase()
    var q = root.needle
    if (!q) return 1
    if (t.indexOf(q) === 0) return 100
    var words = t.split(/[\s._-]+/)
    for (var w = 0; w < words.length; w++) if (words[w].indexOf(q) === 0) return 80
    if (t.indexOf(q) >= 0) return 60
    var letters = q.replace(/\s+/g, "")
    var at = 0
    var first = -1
    for (var i = 0; i < letters.length; i++) {
      at = t.indexOf(letters.charAt(i), at)
      if (at < 0) return 0
      if (first < 0) first = at
      at++
    }
    return 20 + Math.round(19 * letters.length / (at - first))
  }

  // The same in-order match as a regex for fd, which only gathers candidates;
  // score() ranks them.
  function fuzzyPattern(text) {
    var out = []
    var letters = String(text || "").replace(/\s+/g, "")
    for (var i = 0; i < letters.length; i++) {
      var c = letters.charAt(i)
      out.push("\\.+*?()|[]{}^$#&-~".indexOf(c) >= 0 ? "\\" + c : c)
    }
    return out.join(".*")
  }

  // Files are the slow half of a search, so they are debounced and kept apart
  // from the instant app and action rows.
  Timer {
    id: fileSearch
    interval: 140
    onTriggered: {
      if (root.needle.length < 2) { root.fileHits = []; root.fileNeedle = ""; return }
      fileProc.running = false
      fileProc.command = ["fd", "--max-depth", "4", "--max-results", "300", "--ignore-case",
        "--exclude", ".git", "--exclude", "node_modules", "--", root.fuzzyPattern(root.needle), Quickshell.env("HOME")]
      fileProc.running = true
    }
  }

  Process {
    id: fileProc
    stdout: StdioCollector {
      onStreamFinished: {
        var home = Quickshell.env("HOME")
        var hits = []
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
          var path = lines[i].trim()
          if (!path) continue
          var clean = path.slice(-1) === "/" ? path.slice(0, -1) : path
          var name = clean.split("/").pop()
          var dir = clean.slice(0, clean.length - name.length - 1).replace(home, "~")
          var s = root.score(name)
          if (s > 0) hits.push({ label: name, note: dir || "~", path: clean, score: s, depth: clean.split("/").length })
        }
        // Best match first; on a tie, the one nearer home, then the shorter name.
        hits.sort(function(a, b) { return b.score - a.score || a.depth - b.depth || a.label.length - b.label.length })
        root.fileHits = hits.slice(0, 3)
        root.fileNeedle = root.needle
      }
    }
  }

  // One row shape for all three sources, so the form never has to know which
  // kind it is drawing. `app`, `action` and `path` are what activation reads.
  readonly property var results: {
    var needle = root.needle
    var out = []

    if (!needle) {
      for (var i = 0; i < apps.length && out.length < Motion.maxRows; i++) {
        out.push({ kind: "app", id: "app:" + apps[i].id, label: apps[i].name, note: String(apps[i].entry.genericName || apps[i].id), icon: String(apps[i].entry.icon || ""), app: apps[i] })
      }
      return out
    }

    for (var j = 0; j < apps.length; j++) {
      var app = apps[j]
      var entry = app.entry
      var s = Math.max(root.score(app.name), root.score(entry.genericName) - 5, root.score(app.id) - 10, root.score(entry.comment) - 15)
      try {
        if (entry.keywords && typeof entry.keywords.join === "function") {
          for (var k = 0; k < entry.keywords.length; k++) s = Math.max(s, root.score(entry.keywords[k]) - 15)
        }
      } catch (error) {}
      if (s <= 0) continue
      out.push({ kind: "app", id: "app:" + app.id, label: app.name, note: String(entry.genericName || entry.comment || app.id), icon: String(entry.icon || ""), score: s, app: app })
    }

    for (var m = 0; m < root.actionCatalog.length; m++) {
      var action = root.actionCatalog[m]
      var as = Math.max(root.score(action.title), root.score(action.note) - 30)
      if (as <= 0) continue
      out.push({ kind: "action", id: "action:" + m, label: action.title, note: action.note, score: as, action: action.run })
    }

    if (root.fileNeedle === needle) {
      for (var f = 0; f < root.fileHits.length; f++) {
        var hit = root.fileHits[f]
        out.push({ kind: "file", id: "file:" + hit.path, label: hit.label, note: hit.note, score: hit.score, path: hit.path })
      }
    }

    out.sort(function(a, b) {
      if (a.score !== b.score) return b.score - a.score
      var rank = { app: 0, action: 1, file: 2 }
      return rank[a.kind] - rank[b.kind]
    })
    return out.slice(0, Motion.maxRows)
  }

  onQueryChanged: {
    if (form !== "launch") return
    fileSearch.restart()
  }

  function launch(app) {
    if (!app) return
    home()
    app.entry.execute()
  }

  function launcherWith(text) {
    if (form !== "launch") toggleForm("launch")
    query = String(text || "")
  }

  // ---- clipboard -----------------------------------------------------------

  // The history lives in ClipboardStore (Omarchy's own file) so this form and
  // the clipboard card read and restore the same entries.
  function loadClips() {
    ClipboardStore.refresh()
  }

  function copyClip(index) {
    if (index < 0) return
    ClipboardStore.restore(index)
    home()
  }

  // ---- themes --------------------------------------------------------------

  property var themes: []
  property string theme: ""

  Process {
    id: themeList
    command: ["sh", "-c", "omarchy-theme-list 2>/dev/null; omarchy-theme-current 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        var lines = text.split("\n").filter(function(line) { return line.trim().length > 0 })
        if (lines.length === 0) return
        var current = lines[lines.length - 1].trim()
        var names = lines.slice(0, -1)
        // `omarchy-theme-current` prints the theme name; the list above it
        // prints display names. Keep the display names for the rows.
        root.theme = current
        root.themes = names
      }
    }
  }

  function loadThemes() {
    themeList.running = false
    themeList.running = true
  }

  function applyTheme(name) {
    if (!name) return
    home()
    Util.execDetached("omarchy-theme-set " + Util.shellQuote(name))
    loadThemes()
  }

  // ---- the on-screen display ----------------------------------------------

  function showOsd(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson) || {} } catch (error) { payload = {} }
    osdIcon = String(payload.icon || "")
    osdMessage = String(payload.message || "")
    osdText = String(payload.progressText || "")
    var value = Number(payload.value)
    osdValue = payload.value === undefined || payload.value === "" || isNaN(value) ? -1 : value
    var duration = Number(payload.duration)
    osdDuration = duration > 0 ? duration : Motion.osdDuration
    osdActive = true
    osdTimer.restart()
  }

  Timer {
    id: osdTimer
    interval: root.osdDuration
    onTriggered: root.osdActive = false
  }

  // ---- first-party services the control centre drives ----------------------

  // The shell is injected after the bar is built and a service can start
  // later still, so keep looking until all three answer. Asking for
  // omarchy.notifications reaches whichever clone stands in for it.
  property var nightlight: null
  property var notifications: null
  property var idle: null
  readonly property bool servicesResolved: !!nightlight && !!notifications && !!idle

  function resolveServices() {
    if (!shell || typeof shell.firstPartyServiceFor !== "function") return
    if (!nightlight) nightlight = shell.firstPartyServiceFor("omarchy.nightlight")
    if (!notifications) notifications = shell.firstPartyServiceFor("omarchy.notifications")
    if (!idle) idle = shell.firstPartyServiceFor("omarchy.idle")
  }

  onShellChanged: resolveServices()

  Timer {
    interval: 2000
    repeat: true
    running: !!root.shell && !root.servicesResolved
    onTriggered: root.resolveServices()
  }

  // ---- services ------------------------------------------------------------

  SystemState {
    id: sys
    // Nothing polls while the island is just a clock. The menu and every
    // larger form need live readings; the resting shape does not.
    active: root.open
  }

  // ---- windows -------------------------------------------------------------

  Variants {
    model: Quickshell.screens

    IslandSurface {
      island: root
      system: sys
    }
  }

  // ---- commands ------------------------------------------------------------

  ShellIpc {
    target: "sumi2.island"
    function launch() { root.toggleForm("launch") }
    function launcherWith(text: string) { root.launcherWith(text) }
    function search() { root.toggleForm("launch") }
    function command() { root.toggleForm("command") }
    function clipboard() { root.toggleForm("clipboard") }
    function control() { root.toggleForm("control") }
    function media() { root.toggleForm("media") }
    function power() { root.toggleForm("power") }
    function theme() { root.toggleForm("theme") }
    function session() { root.toggleForm("power") }
    function split() { root.toggleSplit() }
    function strip() { root.toggleStrip() }
    function close() { root.home() }
    function toggle() { root.open ? root.home() : root.toggleForm("launch") }
    function osd(payloadJson: string) { root.showOsd(payloadJson) }
  }

  // Stands in for the stock on-screen display, so `omarchy osd` and every
  // volume and brightness key keep working with the island drawing them.
  ShellIpc {
    target: "osd"
    function show(payloadJson: string) { root.showOsd(payloadJson) }
    function open(payloadJson: string) { root.showOsd(payloadJson) }
  }
}
