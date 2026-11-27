import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "ClockModel.js" as Model
import "SumiMotion.js" as SumiMotion

// Omarchy's calendar (omarchy.clock's panel), in the Sumi style, opened by
// clicking the time. Everything the stock one does, it does:
//
// - Today's date heads it; a click on it comes back to today.
// - The year so far, as a rail. Double-clicking it asks for a birth year and
//   a life expectancy, and a second rail measures one against the other
//   (memento mori); double-clicking that one puts it away again.
// - A month grid, always six rows, with ISO week numbers down the side. The
//   week-number heading switches the week between Monday and Sunday.
// - Chevrons and the scroll wheel step the month. Keys: ←/→ (h/l) and [ ]
//   step the month, ↑/↓ (k/j) and { } the year, Enter or T is today, W
//   switches the week start, Esc closes.
//
// The week start and the birth year are kept on omarchy.clock's layout entry
// in shell.json, where the stock calendar keeps them, so the two agree. The
// date math is Omarchy's own (ClockModel.js).
//
// Mapped once and parked in a one-pixel corner while closed, like the
// control center: opening is a resize, not a new surface.
PanelWindow {
  id: cal

  required property var host
  required property var bar
  required property string screenName
  required property Item anchorItem

  readonly property var ds: host.ds
  readonly property bool wanted: host.calendarScreen === screenName

  readonly property color ink: ds.ink
  readonly property color ink2: ds.ink2
  readonly property color ink3: ds.ink3
  readonly property string family: ds.fontUi
  readonly property int bump: ds.textBump

  // ---- settings (omarchy.clock's entry) -----------------------------------------

  readonly property var savedEntry: host.entryFor("omarchy.clock")
  // Applied here first so the panel redraws on the click itself; the
  // shell.json write comes back as the same value.
  property var localEntry: null
  onSavedEntryChanged: localEntry = null
  readonly property var settings: localEntry || savedEntry || ({})

  function setting(key, fallback) {
    var value = settings ? settings[key] : undefined
    return value === undefined || value === null ? fallback : value
  }

  function persistSettings(values) {
    var entry = { id: "omarchy.clock" }
    for (var existing in settings) if (existing !== "id") entry[existing] = settings[existing]
    for (var key in values) entry[key] = values[key]
    localEntry = entry
    host.updateEntry("omarchy.clock", entry)
  }

  // ---- dates -------------------------------------------------------------------

  // Names and the default week start follow the Omarchy language.
  readonly property var labelLocale: Qt.locale(Commons.I18n.formatLocale)

  property date today: new Date()
  readonly property string todayKey: Model.keyForDate(today)
  property int viewYear: today.getFullYear()
  property int viewMonth: today.getMonth()
  readonly property date viewDate: new Date(viewYear, viewMonth, 1, 12)
  readonly property bool viewingCurrentMonth: viewYear === today.getFullYear() && viewMonth === today.getMonth()

  readonly property real yearDone: Model.yearProgress(today.getFullYear(), today.getMonth(), today.getDate())
  readonly property int yearDonePercent: Model.yearProgressPercent(today.getFullYear(), today.getMonth(), today.getDate())

  readonly property int birthYear: Model.parseBirthYear(setting("birthYear", 0), today.getFullYear())
  readonly property int age: Model.ageFromBirthYear(birthYear, today.getFullYear())
  readonly property int lifeExpectancy: Model.parseLifeExpectancy(setting("lifeExpectancy", 0))
  readonly property real lifeDone: Model.lifeProgress(age, lifeExpectancy)
  readonly property int lifeDonePercent: Model.lifeProgressPercent(age, lifeExpectancy)
  property bool editingLife: false

  readonly property int weekStart: Model.normalizedWeekStart(setting("weekStartDay", null), labelLocale.firstDayOfWeek)
  readonly property string nextWeekStartLabel: labelLocale.dayName(Model.toggledWeekStart(weekStart), Locale.LongFormat)
  readonly property var weekdays: Model.weekdayOrder(weekStart)
  readonly property var weeks: Model.monthGrid(viewYear, viewMonth, weekStart, todayKey)
  readonly property string monthYearLabel: Commons.I18n.t("clock.monthYear")
    .arg(labelLocale.standaloneMonthName(viewMonth, Locale.LongFormat))
    .arg(viewDate.toLocaleDateString(labelLocale, "yyyy"))

  function goToToday() {
    viewYear = today.getFullYear()
    viewMonth = today.getMonth()
  }

  function moveMonth(delta) {
    var next = Model.stepMonth(viewYear, viewMonth, delta)
    viewYear = next.year
    viewMonth = next.month
  }

  function moveYear(delta) { moveMonth(delta * 12) }

  function setWeekStart(day) {
    var next = Model.normalizedWeekStart(day, weekStart)
    if (next === weekStart) return
    persistSettings({ weekStartDay: Model.weekStartSettingName(next) })
  }

  function toggleWeekStart() { setWeekStart(Model.toggledWeekStart(weekStart)) }

  function weekdayLabel(weekday) {
    return String(labelLocale.dayName(weekday, Locale.ShortFormat)).toUpperCase()
  }

  function startEditingLife() {
    editingLife = true
    bornField.text = birthYear > 0 ? String(birthYear) : ""
    expectancyField.text = String(lifeExpectancy)
    bornField.selectText()
    bornField.focusText()
  }

  function cancelEditingLife() {
    editingLife = false
    panel.forceActiveFocus()
  }

  function commitLife() {
    var born = Model.parseBirthYear(bornField.text, today.getFullYear())
    var span = Model.parseLifeExpectancy(expectancyField.text)
    if (born !== birthYear || span !== lifeExpectancy) persistSettings({ birthYear: born, lifeExpectancy: span })
    cancelEditingLife()
  }

  // The expectancy stays in the config, so a birth year set again brings your
  // own number back rather than the default.
  function clearLife() {
    if (birthYear <= 0) return
    persistSettings({ birthYear: 0 })
  }

  // Shared by both fields: Tab hops to the other, Enter commits the pair,
  // Escape drops the lot.
  function handleLifeKey(event, other) {
    if (event.key === Qt.Key_Escape) {
      cancelEditingLife()
      event.accepted = true
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      commitLife()
      event.accepted = true
    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
      other.selectText()
      other.focusText()
      event.accepted = true
    }
  }

  // Ticks on the epoch clock, as Omarchy's WallClock does: local wall time
  // repeats an hour when daylight saving ends. Rolls today over at midnight,
  // and the view with it if it was showing this month.
  Timer {
    id: wallClock
    property date date: new Date()
    function arm() {
      interval = Model.msUntilNextTick(Date.now(), 60000)
      restart()
    }
    onTriggered: {
      date = new Date()
      arm()
    }
    onDateChanged: {
      if (Model.keyForDate(date) === cal.todayKey) return
      var follow = cal.viewingCurrentMonth
      cal.today = date
      if (follow) cal.goToToday()
    }
    Component.onCompleted: arm()
  }

  onWantedChanged: {
    if (wanted) {
      today = new Date()
      goToToday()
      Qt.callLater(function() { if (cal.wanted) panel.forceActiveFocus() })
    } else if (editingLife) {
      editingLife = false
    }
  }

  // ---- surface -----------------------------------------------------------------

  readonly property real appear: appearSpring.value
  SumiSpring {
    id: appearSpring
    animated: Style.duration(1) > 0
    response: cal.wanted ? cal.ds.openResponse : cal.ds.closeResponse
    dampingRatio: cal.wanted ? cal.ds.openDamping : cal.ds.closeDamping
    target: cal.wanted ? 1 : 0
  }
  readonly property bool settledClosed: !wanted && appear <= 0 && !appearSpring.moving

  screen: bar.screen
  visible: !!bar.screen
  anchors { top: true; left: true; bottom: !settledClosed; right: !settledClosed }
  implicitWidth: 1
  implicitHeight: 1
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "sumi-calendar"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  Item { id: inputCover; anchors.fill: parent }
  mask: Region { item: cal.wanted ? inputCover : null }

  Binding { target: cal.contentItem; property: "opacity"; value: Math.max(0, Math.min(1, cal.appear / cal.ds.opaqueAt)) }

  // Clicking on another monitor closes it too.
  DismissTwins {
    active: cal.wanted
    ownScreen: cal.screen
    onDismissed: cal.host.closeCalendar()
  }

  MouseArea {
    anchors.fill: parent
    onClicked: cal.host.closeCalendar()
  }

  readonly property real cellW: Style.space(36)
  readonly property real cellH: Style.space(32)
  readonly property real weekCol: Style.space(28)
  readonly property real gridWidth: weekCol + 7 * cellW

  // ---- tooltip, drawn in this window ----------------------------------------------

  property Item tipTarget: null
  property string tipText: ""
  function tip(target, text) { tipTarget = target; tipText = text }
  function untip(target) { if (tipTarget === target) tipTarget = null }

  Rectangle {
    id: tipBubble
    z: 10
    visible: cal.wanted && !!cal.tipTarget && cal.tipText !== ""
    readonly property point at: {
      if (!cal.tipTarget) return Qt.point(0, 0)
      void(cal.tipTarget.width)
      return cal.tipTarget.mapToItem(cal.contentItem, cal.tipTarget.width / 2, cal.tipTarget.height)
    }
    x: Math.round(at.x - width / 2)
    y: Math.round(at.y + Style.space(6))
    width: tipLabel.implicitWidth + Style.space(16)
    height: tipLabel.implicitHeight + Style.space(8)
    radius: cal.ds.rChip
    color: Commons.Color.tooltip.background
    border.width: 1
    border.color: Util.alpha(Commons.Color.tooltip.text, 0.12)

    Text {
      id: tipLabel
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: cal.tipText
      color: Commons.Color.tooltip.text
      font.family: cal.family
      font.pixelSize: 11 + cal.bump
    }
  }

  // ---- the card -------------------------------------------------------------------

  Rectangle {
    id: panel
    x: Math.round((parent.width - width) / 2)
    // Hangs straight under the pill's time, centred on it so the pill and
    // the calendar read as one island.
    y: cal.host.barSize + Style.space(-4)
    width: cal.gridWidth + Style.space(28)
    height: body.implicitHeight + Style.space(28)
    radius: cal.ds.rIsland
    color: "transparent"
    // Opens from the time in the bar, not from the middle of the card.
    transform: Scale {
      origin.x: SumiMotion.originX(panel, cal.anchorItem, panel.width / 2)
      origin.y: 0
      xScale: cal.ds.settleFrom + (1 - cal.ds.settleFrom) * cal.appear
      yScale: xScale
    }

    SumiIsland {
      anchors.fill: parent
      radius: cal.ds.rIsland
      color: cal.ds.island
      flushTop: true
      shadowAbove: false
      strength: cal.appear
    }

    focus: cal.wanted
    Keys.onPressed: function(event) {
      if (cal.editingLife) return
      var k = event.key
      var t = event.text
      if (k === Qt.Key_Escape) cal.host.closeCalendar()
      else if (k === Qt.Key_Left || t === "h") cal.moveMonth(-1)
      else if (k === Qt.Key_Right || t === "l") cal.moveMonth(1)
      else if (k === Qt.Key_Up || t === "k") cal.moveYear(-1)
      else if (k === Qt.Key_Down || t === "j") cal.moveYear(1)
      else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space || t === "t" || t === "T") cal.goToToday()
      else if (t === "[") cal.moveMonth(-1)
      else if (t === "]") cal.moveMonth(1)
      else if (t === "{") cal.moveYear(-1)
      else if (t === "}") cal.moveYear(1)
      else if (t === "w" || t === "W") cal.toggleWeekStart()
      else return
      event.accepted = true
    }

    MouseArea { anchors.fill: parent }

    Column {
      id: body
      x: Style.space(14)
      y: Style.space(14)
      width: cal.gridWidth
      spacing: Style.space(12)

      // ---- today, which is also the way back to it -------------------------------
      Item {
        width: body.width
        height: Style.space(24)

        Row {
          id: hero
          anchors.left: parent.left
          anchors.leftMargin: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(8)
          readonly property color tone: heroHover.hovered && !cal.viewingCurrentMonth ? cal.ink2 : cal.ink

          SumiIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: "calendar"
            size: 15
            color: hero.tone
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: cal.today.toLocaleDateString(cal.labelLocale, Commons.I18n.t("clock.dayMonthFormat"))
            color: hero.tone
            font.family: cal.family
            font.pixelSize: 15 + cal.bump
            font.weight: Font.DemiBold
          }

          HoverHandler {
            id: heroHover
            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: hovered ? cal.tip(hero, Commons.I18n.t("clock.backToToday")) : cal.untip(hero)
          }
          TapHandler { onTapped: cal.goToToday() }
        }
      }

      // ---- the year so far; double-click for the life rail --------------------------
      Item {
        width: body.width
        height: Style.space(22)

        Rail {
          id: yearRail
          anchors.fill: parent
          visible: !cal.editingLife
          label: Commons.I18n.formatNumber(cal.today.getFullYear())
          value: cal.yearDone
          readout: Commons.I18n.formatNumber(cal.yearDonePercent) + "%"
        }

        TapHandler {
          enabled: !cal.editingLife
          onDoubleTapped: cal.startEditingLife()
        }

        // Born ____  Live to __
        Row {
          visible: cal.editingLife
          anchors.centerIn: parent
          spacing: Style.space(8)

          RailLabel { anchors.verticalCenter: parent.verticalCenter; text: Commons.I18n.t("clock.born") }
          LifeField {
            id: bornField
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(64)
            placeholder: Commons.I18n.t("clock.year")
            Keys.onPressed: function(event) { cal.handleLifeKey(event, expectancyField) }
          }
          Item { width: Style.space(4); height: 1 }
          RailLabel { anchors.verticalCenter: parent.verticalCenter; text: Commons.I18n.t("clock.liveTo") }
          LifeField {
            id: expectancyField
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(48)
            placeholder: "90"
            Keys.onPressed: function(event) { cal.handleLifeKey(event, bornField) }
          }
        }
      }

      // ---- memento mori, once a birth year is set -------------------------------------
      Rail {
        id: lifeRail
        visible: cal.birthYear > 0
        width: body.width
        height: Style.space(22)
        label: Commons.I18n.t("clock.life")
        value: cal.lifeDone
        readout: Commons.I18n.formatNumber(cal.lifeDonePercent) + "%"

        HoverHandler { onHoveredChanged: hovered ? cal.tip(lifeRail, "Memento Mori") : cal.untip(lifeRail) }
        TapHandler { onDoubleTapped: cal.clearLife() }
      }

      Rectangle { width: body.width; height: 1; color: cal.ds.line }

      // ---- month, and the way through it -------------------------------------------
      Item {
        width: body.width
        height: Style.space(24)

        Text {
          anchors.left: parent.left
          anchors.leftMargin: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: cal.monthYearLabel.toUpperCase()
          color: cal.ink
          font.family: cal.family
          font.pixelSize: 12 + cal.bump
          font.weight: Font.DemiBold
          font.letterSpacing: 1
        }

        Row {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(2)

          StepButton { glyph: "back"; tipText: Commons.I18n.t("clock.previousMonth"); onStepped: cal.moveMonth(-1) }
          StepButton { glyph: "chevron"; tipText: Commons.I18n.t("clock.nextMonth"); onStepped: cal.moveMonth(1) }
        }
      }

      // ---- the grid: always six rows, so stepping never moves the panel ------------------
      Column {
        width: body.width
        spacing: Style.space(2)

        WheelHandler {
          // Horizontal wheels and touchpad side-scrolls report y === 0.
          onWheel: function(event) {
            if (event.angleDelta.y === 0) return
            cal.moveMonth(event.angleDelta.y > 0 ? -1 : 1)
          }
        }

        Row {
          // The week-number heading is the week-start toggle.
          Rectangle {
            id: weekToggle
            width: cal.weekCol
            height: Style.space(20)
            radius: cal.ds.rChip
            color: weekHover.hovered ? cal.ds.raised2 : "transparent"

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: Commons.I18n.t("clock.weekShort")
              color: weekHover.hovered ? cal.ink : cal.ink3
              font.family: cal.family
              font.pixelSize: 10 + cal.bump
              font.weight: Font.DemiBold
              font.letterSpacing: 1
            }

            HoverHandler {
              id: weekHover
              cursorShape: Qt.PointingHandCursor
              onHoveredChanged: hovered ? cal.tip(weekToggle, Commons.I18n.t("clock.startWeeksOn").arg(cal.nextWeekStartLabel)) : cal.untip(weekToggle)
            }
            TapHandler { onTapped: cal.toggleWeekStart() }
          }

          Repeater {
            model: cal.weekdays

            Text {
              required property var modelData
              width: cal.cellW
              height: Style.space(20)
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
              textFormat: Text.PlainText
              text: cal.weekdayLabel(modelData)
              color: cal.ink3
              font.family: cal.family
              font.pixelSize: 10 + cal.bump
              font.weight: Font.DemiBold
              font.letterSpacing: 1
            }
          }
        }

        Repeater {
          model: cal.weeks

          Row {
            id: weekRow
            required property var modelData

            Text {
              width: cal.weekCol
              height: cal.cellH
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
              textFormat: Text.PlainText
              text: Commons.I18n.formatNumber(weekRow.modelData.week)
              color: cal.ink3
              opacity: 0.75
              font.family: cal.ds.fontMono
              font.pixelSize: 10 + cal.bump
            }

            Repeater {
              model: weekRow.modelData.days

              Item {
                id: dayCell
                required property var modelData
                width: cal.cellW
                height: cal.cellH

                Rectangle {
                  anchors.centerIn: parent
                  width: Style.space(28)
                  height: Style.space(28)
                  radius: width / 2
                  color: dayCell.modelData.today ? cal.ink : "transparent"
                }

                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: Commons.I18n.formatNumber(dayCell.modelData.day)
                  color: dayCell.modelData.today ? cal.ds.onInk
                    : !dayCell.modelData.inMonth ? Qt.rgba(cal.ink.r, cal.ink.g, cal.ink.b, 0.22)
                    : dayCell.modelData.weekend ? cal.ink2 : cal.ink
                  font.family: cal.family
                  font.pixelSize: 12 + cal.bump
                  font.weight: dayCell.modelData.today ? Font.DemiBold : Font.Normal
                  font.features: { "tnum": 1 }
                }
              }
            }
          }
        }
      }
    }
  }

  // ---- pieces -------------------------------------------------------------------------

  // A label, a rail and its reading, as the year and life rails are drawn.
  component Rail: Item {
    id: rail
    property string label: ""
    property real value: 0
    property string readout: ""

    RailLabel {
      id: railLabel
      anchors.left: parent.left
      anchors.leftMargin: Style.space(4)
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(40)
      text: rail.label
    }

    Text {
      id: railReadout
      anchors.right: parent.right
      anchors.rightMargin: Style.space(4)
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: rail.readout
      color: cal.ink
      font.family: cal.ds.fontMono
      font.pixelSize: 11 + cal.bump
    }

    Rectangle {
      anchors.left: railLabel.right
      anchors.leftMargin: Style.space(8)
      anchors.right: railReadout.left
      anchors.rightMargin: Style.space(10)
      anchors.verticalCenter: parent.verticalCenter
      height: Style.space(4)
      radius: height / 2
      color: Qt.rgba(cal.ink.r, cal.ink.g, cal.ink.b, 0.10)

      Rectangle {
        width: Math.round(parent.width * Math.max(0, Math.min(1, rail.value)))
        height: parent.height
        radius: parent.radius
        color: cal.ink2
        Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
      }
    }
  }

  component RailLabel: Text {
    textFormat: Text.PlainText
    color: cal.ink3
    font.family: cal.family
    font.pixelSize: 11 + cal.bump
    font.weight: Font.Medium
    font.letterSpacing: 1
  }

  component LifeField: Rectangle {
    id: field
    property alias text: input.text
    property string placeholder: ""
    function selectText() { input.selectAll() }
    function focusText() { input.forceActiveFocus() }

    height: Style.space(22)
    radius: cal.ds.rChip
    color: cal.ds.raised2
    border.width: 1
    border.color: input.activeFocus ? Qt.rgba(cal.ink.r, cal.ink.g, cal.ink.b, 0.3) : cal.ds.line

    TextInput {
      id: input
      anchors.fill: parent
      anchors.leftMargin: Style.space(6)
      anchors.rightMargin: Style.space(6)
      verticalAlignment: TextInput.AlignVCenter
      color: cal.ink
      selectionColor: Qt.rgba(cal.ink.r, cal.ink.g, cal.ink.b, 0.25)
      selectedTextColor: cal.ink
      font.family: cal.ds.fontMono
      font.pixelSize: 12 + cal.bump
      inputMethodHints: Qt.ImhDigitsOnly
      maximumLength: 4
      Keys.forwardTo: [field]
    }

    Text {
      anchors.fill: input
      verticalAlignment: Text.AlignVCenter
      visible: input.text === ""
      textFormat: Text.PlainText
      text: field.placeholder
      color: cal.ink3
      font: input.font
    }
  }

  component StepButton: Rectangle {
    id: stepButton
    property string glyph: ""
    property string tipText: ""
    signal stepped()

    width: Style.space(24)
    height: Style.space(22)
    radius: cal.ds.rChip
    color: stepHover.hovered ? cal.ds.raised2 : "transparent"

    SumiIcon {
      anchors.centerIn: parent
      name: stepButton.glyph
      size: 13
      color: cal.ink2
    }

    HoverHandler {
      id: stepHover
      cursorShape: Qt.PointingHandCursor
      onHoveredChanged: hovered ? cal.tip(stepButton, stepButton.tipText) : cal.untip(stepButton)
    }
    TapHandler { onTapped: stepButton.stepped() }
  }
}
