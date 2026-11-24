import QtQuick
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons
import "Motion.js" as Motion
import "."

// The island's menu: the capsule opened tall. The time with the whole date in
// the left wing, what is playing in the right, and one dot per destination on
// the rule under the media line. It is reached by resting on the idle capsule;
// each dot is a form the same shape grows into, and the art is the way into
// the player.
//
// The week strip and the six glyph cells this replaces were a second bar drawn
// inside the first: seven columns of two-line text and a row of bordered
// squares, none of it the size of anything else. What is left is the two
// things a bar is asked for at a glance — the time and what is on — and a
// single row of dots for everything that is not.
Item {
  id: form

    required property var island
    // The surface owns SystemState; ask it to hand the readings down rather
    // than polling the same buses twice from inside the menu.
    property var system: null
    property bool shown: false

    signal glyphHovered(string name)
    signal glyphUnhovered(string name)
    signal glyphActivated(string name)

    readonly property color ink: "#ffffff"
    readonly property color accent: Commons.Color.accent
    readonly property color inkQuiet: Qt.rgba(1, 1, 1, Motion.menuInkQuiet)
    readonly property color dotQuiet: Util.alpha(accent, Motion.menuDotQuiet)

    readonly property var destinations: [
        { name: "launch", label: "Launcher" },
        { name: "clipboard", label: "Clipboard" },
        { name: "control", label: "Control centre" },
        { name: "media", label: "Player" },
        { name: "theme", label: "Themes" },
        { name: "power", label: "Power" }
    ]

    property date now: new Date()

    // The clock is a doorway, not a navigation: the panel is drawn inside the
    // same shape and revealed by the island's springs, so only `expanded` has
    // to leave this form for the surface to size the capsule.
    property bool clockOpen: false
    readonly property bool expanded: clockOpen
    readonly property int expandedWidth: 438
    readonly property int expandedHeight: 535

    onShownChanged: if (!shown) clockOpen = false

    function closeExpanded() { clockOpen = false }

    // The menu reads the player itself because the surface hands it the island
    // and nothing else. It picks by the same rule as SystemState, so the two
    // never disagree about which player is the one playing.
    readonly property var player: {
        var values = Mpris.players.values
        for (var i = 0; i < values.length; i++)
            if (values[i].playbackState === MprisPlaybackState.Playing) return values[i]
        return values.length > 0 ? values[0] : null
    }
    readonly property bool hasArt: !!player && !!player.trackArtUrl

    // Drawn once at its own size and fitted to the shape, so the menu is the
    // same composition while the capsule is still springing open instead of
    // its two wings sliding apart on the way.
    readonly property real fit: Math.min(width / Motion.menuWidth, height / Motion.menuHeight)

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: form.now = new Date()
    }

    Item {
        id: design

        width: Motion.menuWidth
        height: Motion.menuHeight
        // Pinned to the shape's top edge, not its centre: the resting clock is
        // drawn at the capsule's top, so the menu's clock has to land on the
        // same row or the hover jumps it upward before the shape grows.
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        scale: form.fit
        transformOrigin: Item.Center
        opacity: form.expanded ? 0 : 1
        visible: opacity > 0

        // The menu leaves before the shape moves and comes back after it has
        // settled, so the two compositions never overlap mid-morph.
        Behavior on opacity {
            SequentialAnimation {
                PauseAnimation { duration: form.expanded ? 0 : Motion.contentLead }
                NumberAnimation {
                    duration: form.expanded ? Motion.contentOut : Motion.contentIn
                    easing.type: Easing.OutCubic
                }
            }
        }

        // ---- left wing: the time, and the day under it ---------------------

        Column {
            id: clockStack

            x: Motion.menuEdge
            y: 0
            height: Motion.idleHeight
            // The time is set on the resting pill's own centre line, so the
            // hover leaves it exactly where the clock was. A pixel up, because
            // the larger face carries more leading above its caps than the 13px
            // one does, and its ink would otherwise sit low in the band.
            anchors.verticalCenter: parent.top
            anchors.verticalCenterOffset: Motion.idleHeight / 2 - Motion.menuClockLift
            spacing: 0

            Text {
                id: clock

                text: Qt.formatTime(form.now, "HH:mm")
                color: form.ink
                font.family: Motion.fontUi
                font.pixelSize: Motion.menuClockSize
                font.weight: Font.DemiBold
                renderType: Text.NativeRendering
            }

            Text {
                text: Qt.formatDate(form.now, "dddd, MMMM d")
                color: form.inkQuiet
                font.family: Motion.fontUi
                font.pixelSize: Motion.menuDateSize
                font.weight: Font.Normal
                renderType: Text.NativeRendering
            }
        }

        // The whole date and time block is the target: a click grows this
        // capsule into the control card, and the card's own click-away and
        // header bring it back.
        MouseArea {
            anchors.fill: clockStack
            anchors.margins: -8
            enabled: !form.expanded
            visible: enabled
            onClicked: form.clockOpen = true
        }

        // ---- right wing: what is playing, then the destinations ------------

        Item {
            id: mediaWing

            width: Motion.menuStack
            height: mediaLine.height + Motion.menuRuleGap + 1 + Motion.menuDotsGap + Motion.menuDotHeight
            anchors.right: parent.right
            anchors.rightMargin: Motion.menuEdge
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: Motion.menuStackDrop

            Item {
                id: mediaLine

                width: parent.width
                height: Motion.menuMediaArt

                Rectangle {
                    id: art

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Motion.menuMediaArt
                    height: Motion.menuMediaArt
                    radius: Motion.menuMediaArtRadius
                    color: Qt.rgba(1, 1, 1, 0.08)
                    clip: true

                    Image {
                        id: artImage

                        anchors.fill: parent
                        source: form.hasArt ? form.player.trackArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !artImage.visible
                        text: Motion.glyph.music
                        color: Qt.rgba(1, 1, 1, 0.4)
                        font.family: Motion.fontIcon
                        font.pixelSize: 15
                        renderType: Text.NativeRendering
                    }

                    // The art is the one thing in either wing that reads as a
                    // button, so a click opens the player. A rest on it does
                    // not morph: it sits directly over the dot row, and a
                    // stray morph there would fight the dots for the pointer.
                    MouseArea {
                        anchors.fill: parent
                        onClicked: form.glyphActivated("media")
                    }
                }

                Column {
                    id: mediaText

                    anchors.left: parent.left
                    anchors.right: art.left
                    anchors.rightMargin: Motion.menuMediaGap
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideRight
                        text: form.player && form.player.trackTitle ? form.player.trackTitle : "Nothing playing"
                        color: form.player && form.player.trackTitle ? form.ink : form.inkQuiet
                        font.family: Motion.fontUi
                        font.pixelSize: Motion.menuTitleSize
                        font.weight: Font.DemiBold
                        renderType: Text.NativeRendering
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideRight
                        text: form.player ? (form.player.trackArtist || form.player.identity || "") : ""
                        color: form.inkQuiet
                        font.family: Motion.fontUi
                        font.pixelSize: Motion.menuArtistSize
                        font.weight: Font.Normal
                        renderType: Text.NativeRendering
                    }
                }
            }

            Rectangle {
                id: rule

                y: mediaLine.height + Motion.menuRuleGap
                width: parent.width
                height: 1
                color: Qt.rgba(1, 1, 1, Motion.hairline)
            }

            Row {
                id: dotRow

                anchors.right: parent.right
                y: rule.y + rule.height + Motion.menuDotsGap
                height: Motion.menuDotHeight
                spacing: Motion.menuDotGap

                Repeater {
                    model: form.destinations

                    Item {
                        id: dot

                        required property var modelData
                        required property int index

                        width: Motion.menuDot
                        height: Motion.menuDotHeight

                        Rectangle {
                            id: pip

                            anchors.centerIn: parent
                            width: hover.hovered ? Motion.menuDotActive : Motion.menuDot
                            height: hover.hovered || dot.modelData.name === form.island.shownForm ? Motion.menuDotHeight : Motion.menuDot
                            radius: height / 2
                            color: hover.hovered || dot.modelData.name === form.island.shownForm ? form.accent : form.dotQuiet

                            Behavior on width { NumberAnimation { duration: Motion.fadeIn; easing.type: Easing.OutCubic } }
                            Behavior on height { NumberAnimation { duration: Motion.fadeIn; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: Motion.fadeIn } }
                        }

                        // The reach outlives the dot: wider and taller than the
                        // pip, and exactly one pitch wide, so the six of them
                        // tile the row without ever claiming the same pointer.
                        Item {
                            id: reach

                            x: -Motion.menuDotGap / 2
                            y: (Motion.menuDotHeight - Motion.menuDotReach) / 2
                            width: Motion.menuDot + Motion.menuDotGap
                            height: Motion.menuDotReach

                            HoverHandler {
                                id: hover

                                onHoveredChanged: {
                                    if (hovered) form.glyphHovered(dot.modelData.name)
                                    else form.glyphUnhovered(dot.modelData.name)
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: form.glyphActivated(dot.modelData.name)
                            }
                        }
                    }
                }
            }
        }
    }

    // Top-anchored rather than centred: the clock and the card share the
    // capsule's top edge, and the spring narrows the shape around this card.
    Item {
        id: expandedDesign

        width: form.expandedWidth
        height: form.expandedHeight
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: form.expanded ? 1 : 0
        visible: opacity > 0
        z: 1

        Behavior on opacity {
            SequentialAnimation {
                PauseAnimation { duration: form.expanded ? Motion.contentLead : 0 }
                NumberAnimation {
                    duration: form.expanded ? Motion.contentIn : Motion.contentOut
                    easing.type: Easing.OutCubic
                }
            }
        }

        PanelForm {
            anchors.fill: parent
            island: form.island
            system: form.system
            now: form.now
            accent: form.accent
            onDismiss: form.closeExpanded()
        }
    }
}
