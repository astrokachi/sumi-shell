pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

// Omarchy's watchers already record clipboard changes into one history file.
// Reading that file here keeps the island from running a second watcher.
Singleton {
    id: root

    // Types cross the module boundary, ids do not, so the singleton's own
    // helpers reach it through this alias.
    readonly property var self: root

    // Omarchy's capture.sh skips password-manager payloads before emitting any
    // JSON, either because CLIPBOARD_STATE=sensitive or because the clipboard
    // offers x-kde-passwordManagerHint. The history has no field for that mime,
    // so the upstream filter is the only place those entries can be dropped.
    readonly property int maxEntries: 200
    readonly property string historyPath: {
        var stateDir = Quickshell.env("XDG_STATE_HOME")
        if (!stateDir) stateDir = Quickshell.env("HOME") + "/.local/state"
        return String(stateDir).replace(/\/+$/, "") + "/omarchy/clipboard-history.json"
    }

    property var _entries: []
    readonly property var entries: _entries

    // Only previews live in entries. Full text stays here so restore() can copy
    // the original payload without putting it in a label or a command line.
    property var _texts: []
    property var _pending: []
    property var _verifyPaths: []
    property int requestId: 0

    function refresh() {
        self.requestId++
        readProc.request = self.requestId
        readProc.running = false
        readProc.running = true
    }

    function finishRead(request, raw) {
        if (request !== self.requestId) return

        var parsed
        try {
            parsed = JSON.parse(String(raw || "").replace(/^﻿/, ""))
        } catch (error) {
            // A mid-write file parses as garbage. Keep the last good list.
            return
        }

        if (!Array.isArray(parsed)) {
            self._entries = []
            self._texts = []
            self._pending = []
            return
        }

        // capture.sh prepends each captured entry, so array order is newest
        // first. Text is {type:"text", text:"..."}; images are
        // {type:"image", mime:"...", path:"...", capturedAt:"..."}.
        var candidates = []
        var paths = []
        var limit = Math.min(parsed.length, self.maxEntries)
        for (var i = 0; i < limit; i++) {
            var value = parsed[i]
            if (!value || typeof value !== "object") continue
            var type = String(value.type || value.kind || "")

            if (type === "text") {
                var text = String(value.text || "")
                if (!text.trim()) continue
                candidates.push({
                    id: "text:" + i,
                    type: "text",
                    label: text.replace(/\s+/g, " ").trim().slice(0, 160),
                    path: "",
                    mime: "text/plain",
                    capturedAt: "",
                    text: text
                })
                continue
            }

            if (type !== "image") continue
            var path = String(value.path || "")
            // Image files are hash-named paths. Reject anything that cannot be
            // matched line by line against find's output.
            if (!path || path.charAt(0) !== "/" || path.indexOf("\n") >= 0) continue
            var mime = String(value.mime || "image/png")
            var stamp = String(value.capturedAt || "").replace(/\s+/g, " ").trim()
            candidates.push({
                id: "image:" + path,
                type: "image",
                label: stamp
                    ? (mime === "image/png" ? "Screenshot from " + stamp : "Image from " + stamp)
                    : "Image",
                path: path,
                mime: mime,
                capturedAt: value.capturedAt === undefined || value.capturedAt === null ? "" : value.capturedAt
            })
            paths.push(path)
        }

        self._pending = candidates
        if (paths.length === 0) {
            self.finishVerify(request, "")
            return
        }

        // Quickshell has no direct file-exists check. One find invocation tests
        // every path without building a shell string or spawning per entry.
        self._verifyPaths = paths
        verifyProc.request = request
        verifyProc.running = false
        verifyProc.running = true
    }

    function finishVerify(request, raw) {
        if (request !== self.requestId) return

        var existing = {}
        var lines = String(raw || "").split("\n")
        for (var i = 0; i < lines.length; i++) if (lines[i]) existing[lines[i]] = true

        var out = []
        var texts = []
        var candidates = self._pending
        for (var j = 0; j < candidates.length; j++) {
            var candidate = candidates[j]
            if (candidate.type === "image" && !existing[candidate.path]) continue
            out.push({
                id: candidate.id,
                type: candidate.type,
                label: candidate.label,
                path: candidate.path,
                mime: candidate.mime,
                capturedAt: candidate.capturedAt
            })
            texts.push(candidate.text || "")
        }

        self._entries = out
        self._texts = texts
        self._pending = []
        self._verifyPaths = []
    }

    function restore(index) {
        var i = Number(index)
        if (!isFinite(i) || i < 0 || i !== Math.floor(i)) return
        var entry = self.entries[i]
        if (!entry) return

        if (entry.type === "image") {
            var path = String(entry.path || "")
            if (!path) return
            var mime = String(entry.mime || "image/png")
            // execArgv passes the path and mime as positional parameters, so
            // shell metacharacters in a filename stay literal.
            Util.execArgv(["bash", "-c", 'wl-copy --type "$1" < "$2"', "wl-copy", mime, path])
            return
        }

        var text = self._texts[i]
        if (text === undefined || text === null) return
        // Clipboard contents go over stdin, never into a command string.
        textCopy.pending = String(text)
        textCopy.running = false
        textCopy.running = true
    }

    // FileView is Quickshell's file watcher here; there is no standalone
    // FileSystemWatcher type in this version. Callers may still call refresh()
    // when the clipboard form opens if a rewrite races the watcher.
    FileView {
        id: historyWatcher
        path: self.historyPath
        watchChanges: true
        printErrors: false
        onFileChanged: self.refresh()
    }

    Process {
        id: readProc
        property int request: -1
        command: ["cat", "--", self.historyPath]
        stdout: StdioCollector { id: readOut; waitForEnd: true }
        stderr: StdioCollector { waitForEnd: true }
        onExited: self.finishRead(request, readOut.text)
    }

    Process {
        id: verifyProc
        property int request: -1
        command: ["find"].concat(self._verifyPaths).concat(["-maxdepth", "0", "-print"])
        stdout: StdioCollector { id: verifyOut; waitForEnd: true }
        stderr: StdioCollector { waitForEnd: true }
        onExited: self.finishVerify(request, verifyOut.text)
    }

    Process {
        id: textCopy
        property string pending: ""
        command: ["wl-copy"]
        stdinEnabled: true
        stderr: StdioCollector { waitForEnd: true }
        onStarted: {
            write(pending)
            pending = ""
            stdinEnabled = false
        }
        onExited: function() { stdinEnabled = true }
    }

    Component.onCompleted: self.refresh()
}
