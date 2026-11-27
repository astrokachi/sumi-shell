import QtQuick
import qs.Commons

// One bar widget, built from the shell's registry by id.
Item {
  id: slot

  required property var host
  required property var facade
  required property var entry
  property string screenName: ""
  property bool inNotch: false
  property string fixedEdge: "start"
  // Where the entry sits in bar.layout, and the window that drags it.
  property string section: ""
  property int entryIndex: -1
  property var dragWindow: null
  readonly property bool lifted: !!dragWindow && dragWindow.dragHost === slot

  readonly property string moduleName: entry ? Util.canonicalWidgetId(String(entry.id || "")) : ""
  readonly property var moduleSettings: {
    var copy = {}
    if (!entry) return copy
    for (var key in entry) if (key !== "id") copy[key] = entry[key]
    return copy
  }
  readonly property var registryEntry: {
    var registry = host.barWidgetRegistry
    if (!registry || !registry.widgets) return null
    void(registry.revision)
    return registry.widgets[moduleName] || null
  }
  readonly property Item activeItem: loader.item
  readonly property int loaderStatus: loader.status

  // Each widget gets its own bar object, so its shell resolves its services.
  WidgetShell {
    id: widgetShell
    host: slot.host
    moduleName: slot.moduleName
  }

  BarFacade {
    id: ownFacade
    host: slot.host
    ink: slot.facade.ink
    paper: slot.facade.paper
    shell: widgetShell
  }

  // Never hide the slot itself: an item's `visible` includes its parents',
  // so a hidden slot would read its widget as hidden and stay at zero width.
  implicitWidth: loader.item && loader.item.visible ? Math.ceil(loader.item.implicitWidth) : 0
  implicitHeight: host.barSize
  width: implicitWidth
  height: implicitHeight
  // Lifted, it leaves a faint copy where it was; the window draws the one
  // under the pointer.
  opacity: lifted ? 0.25 : dragArmed ? 0.6 : 1
  Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

  Loader {
    id: loader
    anchors.verticalCenter: parent.verticalCenter
    width: item ? Math.ceil(item.implicitWidth) : 0
    height: slot.height
    sourceComponent: slot.registryEntry ? slot.registryEntry.component : null
    onLoaded: slot.inject()
    onStatusChanged: if (status === Loader.Error) console.warn("sumi.notch: widget " + slot.moduleName + " failed to load")
  }

  // Drag the widget along the bar to move it: press and hold it a moment
  // (it dims a little when it can go), then drag. A plain click, even one
  // that wanders a few pixels on a clickpad, always reaches the widget.
  // Above the widget, but handlers alone take nothing from it; only a held
  // press that then travels takes the pointer over.
  property bool dragArmed: false
  readonly property int holdToDragMs: 220

  Item {
    anchors.fill: parent
    z: 1
    visible: !!slot.dragWindow && slot.width > 0

    PointHandler {
      id: holdPoint
      acceptedButtons: Qt.LeftButton
      onActiveChanged: if (!active && !dragHandler.active) slot.dragArmed = false
    }

    Timer {
      interval: slot.holdToDragMs
      running: holdPoint.active && !slot.dragArmed
      onTriggered: slot.dragArmed = true
    }

    DragHandler {
      id: dragHandler
      target: null
      // Until the hold arms it, no distance is far enough.
      dragThreshold: slot.dragArmed ? Style.space(3) : 100000
      grabPermissions: PointerHandler.CanTakeOverFromAnything
      onActiveChanged: {
        if (active) {
          slot.dragWindow.beginDrag(slot, centroid.scenePressPosition, centroid.scenePosition)
        } else {
          slot.dragArmed = false
          if (slot.dragWindow && slot.dragWindow.dragHost === slot) slot.dragWindow.endDrag()
        }
      }
      onCentroidChanged: if (active && slot.dragWindow) slot.dragWindow.trackDrag(centroid.scenePosition)
    }
  }

  function inject() {
    var target = loader.item
    if (!target) return
    if ("fixedEdge" in target) target.fixedEdge = fixedEdge
    if ("bar" in target) target.bar = ownFacade
    if ("moduleName" in target) target.moduleName = moduleName
    if ("settings" in target) target.settings = moduleSettings
  }

  onModuleSettingsChanged: inject()
  onFacadeChanged: inject()

  Component.onCompleted: host.registerWidgetHost(slot)
  Component.onDestruction: host.unregisterWidgetHost(slot)
}
