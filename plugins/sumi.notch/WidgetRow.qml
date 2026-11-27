import QtQuick
import qs.Commons

// The widgets of one or more layout sections, side by side.
Row {
  id: row

  required property var host
  required property var facade
  required property var sections
  property string screenName: ""
  property bool inNotch: false
  property string fixedEdge: "start"
  // The bar window that drags its widgets about (BarWindow), or null for a
  // row whose widgets stay put. Only a row of one section can be dragged in.
  property var dragWindow: null

  spacing: 0

  Repeater {
    model: row.host.entries(row.sections)

    WidgetHost {
      required property var modelData
      required property int index
      section: row.sections.length === 1 ? row.sections[0] : ""
      entryIndex: index
      dragWindow: row.sections.length === 1 ? row.dragWindow : null
      host: row.host
      facade: row.facade
      entry: modelData
      screenName: row.screenName
      inNotch: row.inNotch
      fixedEdge: row.fixedEdge
    }
  }
}
