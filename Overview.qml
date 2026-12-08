import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root

  property var shell: null
  property var manifest: null
  property bool opened: false
  property int selectedIndex: 0

  readonly property int tileWidth: layout.tile
  readonly property int tileHeight: Math.round(tileWidth * 0.62)
  readonly property int gap: Style.space(12)
  readonly property int availableWidth: panel.width - Style.space(40)
  readonly property int availableHeight: panel.height - Style.space(60)

  // The largest thumbnail size at which every workspace fits on screen. Only
  // when even the smallest does not fit does the overview scroll.
  readonly property var layout: {
    var smallest = Style.space(160)
    for (var tile = Style.space(360); tile > smallest; tile -= Style.space(10)) {
      var fit = arrange(tile)
      if (fit.height <= availableHeight) return fit
    }
    return arrange(smallest)
  }

  // Workspace boxes go side by side, wrapping down once the width is full.
  function arrange(tile) {
    var rows = [], row = [], rowWidth = 0, rowHeight = 0, height = 0
    var tileTotal = Math.round(tile * 0.62) + Math.ceil(Style.font.body * 1.5) + gap
    var labelHeight = Math.ceil(Style.font.subtitle * 1.5)
    var maxColumns = Math.max(1, Math.floor((availableWidth - gap) / (tile + gap)))
    for (var i = 0; i < groups.length; i++) {
      var count = groups[i].items.length
      var columns = Math.min(count, maxColumns)
      var lines = Math.ceil(count / columns)
      var boxWidth = columns * (tile + gap) + gap
      var boxHeight = labelHeight + lines * (tileTotal + gap) + gap * 2
      if (row.length && rowWidth + gap + boxWidth > availableWidth) {
        rows.push(row)
        height += rowHeight + gap
        row = []; rowWidth = 0; rowHeight = 0
      }
      rowWidth += (row.length ? gap : 0) + boxWidth
      rowHeight = Math.max(rowHeight, boxHeight)
      row.push({ group: groups[i], columns: columns })
    }
    if (row.length) { rows.push(row); height += rowHeight }
    return { tile: tile, rows: rows, height: height }
  }

  // Windows in workspace order, special workspaces last.
  readonly property var windows: {
    if (!opened) return []
    var list = Hyprland.toplevels.values.filter(function(t) { return t.workspace && t.wayland })
    function rank(t) { return t.workspace.id > 0 ? t.workspace.id : 100000 - t.workspace.id }
    return list.sort(function(a, b) { return rank(a) - rank(b) })
  }

  readonly property var groups: {
    var out = []
    for (var i = 0; i < windows.length; i++) {
      var ws = windows[i].workspace
      if (!out.length || out[out.length - 1].id !== ws.id)
        out.push({ id: ws.id, name: String(ws.name).replace(/^special:/, ""), items: [] })
      out[out.length - 1].items.push({ window: windows[i], index: i })
    }
    return out
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function open(payloadJson) {
    Hyprland.refreshWorkspaces()
    Hyprland.refreshToplevels()
    opened = true
    var active = Hyprland.activeToplevel
    selectedIndex = Math.max(0, windows.indexOf(active))
    Qt.callLater(function() { keys.forceActiveFocus() })
  }

  function close() { opened = false }

  function dismiss() {
    opened = false
    if (shell) shell.hide((manifest && manifest.id) || "atish23.mission-control")
  }

  // Hand the commands to a detached process before closing: closing unloads this
  // plugin, and the switch must happen after the overlay has let go of focus.
  function dispatchAfterClose(commands) {
    Quickshell.execDetached(["sh", "-c", 'sleep 0.15; for c; do hyprctl dispatch "$c"; done', "sh"].concat(commands))
    dismiss()
  }

  function focusWindow(t) {
    if (!t) return
    var address = String(t.address).replace(/^0x/, "")
    if (!/^[0-9a-fA-F]+$/.test(address)) return
    var target = "address:0x" + address
    var commands = ['hl.dsp.focus({ window = "' + target + '" })']
    // A minimized window comes back to the current workspace first.
    if (t.workspace && t.workspace.name === "special:minimized") {
      var current = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
      commands.unshift('hl.dsp.window.move({ workspace = "' + current + '", window = "' + target + '" })')
    }
    dispatchAfterClose(commands)
  }

  function focusGroup(group) {
    if (group.id <= 0) { focusWindow(group.items[0].window); return }
    dispatchAfterClose(['hl.dsp.focus({ workspace = "' + Math.floor(group.id) + '" })'])
  }

  function move(delta) {
    if (windows.length) selectedIndex = (selectedIndex + delta + windows.length) % windows.length
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "omarchy-mission-control"

    Rectangle { anchors.fill: parent; color: Commons.Color.menu.scrim }
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: root.dismiss()
    }

    Item {
      id: keys
      focus: true
      Keys.onPressed: function(event) {
        var n = event.key - Qt.Key_1
        if (event.key === Qt.Key_Escape) root.dismiss()
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) root.move(-1)
        else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down || event.key === Qt.Key_Tab) root.move(1)
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.focusWindow(root.windows[root.selectedIndex])
        else if (n >= 0 && n < 9) root.focusWindow(root.windows[n])
        else return
        event.accepted = true
      }
    }

    Flickable {
      anchors.centerIn: parent
      width: Math.min(column.implicitWidth, root.availableWidth)
      height: Math.min(column.implicitHeight, root.availableHeight)
      interactive: contentHeight > height
      contentWidth: width
      contentHeight: column.implicitHeight
      clip: true

      Column {
        id: column
        spacing: root.gap

        Text {
          visible: root.windows.length === 0
          textFormat: Text.PlainText
          text: strings.t("empty")
          color: Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.title
        }

        Repeater {
          model: root.layout.rows

          Row {
            id: boxRow
            required property var modelData
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.gap

            Repeater {
              model: boxRow.modelData

              Rectangle {
                id: groupCard
                required property var modelData
                readonly property var group: modelData.group

                width: Math.max(grid.implicitWidth, label.implicitWidth) + root.gap * 2
                height: label.implicitHeight + grid.implicitHeight + root.gap * 3
                radius: Style.cornerRadius
                color: Commons.Color.menu.background
                border.color: Commons.Color.menu.border
                border.width: 1

                MouseArea { anchors.fill: parent; onClicked: root.focusGroup(groupCard.group) }

                Text {
                  id: label
                  x: root.gap
                  y: root.gap
                  textFormat: Text.PlainText
                  text: groupCard.group.id > 0
                    ? strings.t("workspace").arg(groupCard.group.name)
                    : groupCard.group.name
                  color: Commons.Color.menu.text
                  font.family: Style.font.menuFamily
                  font.pixelSize: Style.font.subtitle
                  font.bold: true
                }

                Grid {
                  id: grid
                  x: root.gap
                  y: label.y + label.implicitHeight + root.gap
                  columns: groupCard.modelData.columns
                  spacing: root.gap

                  Repeater {
                    model: groupCard.group.items

                    Rectangle {
                      id: tile
                      required property var modelData
                      readonly property bool selected: modelData.index === root.selectedIndex

                      width: root.tileWidth
                      height: root.tileHeight + title.implicitHeight + root.gap
                      radius: Style.cornerRadius
                      color: selected ? Commons.Color.menu.selectedBackground : "transparent"

                      Item {
                        id: frame
                        x: Style.space(6)
                        y: Style.space(6)
                        width: parent.width - Style.space(12)
                        height: root.tileHeight - Style.space(6)

                        ScreencopyView {
                          anchors.centerIn: parent
                          captureSource: root.opened ? tile.modelData.window.wayland : null
                          constraintSize: Qt.size(frame.width, frame.height)
                          live: root.opened
                        }
                      }

                      Text {
                        id: title
                        x: Style.space(8)
                        y: root.tileHeight + Style.space(4)
                        width: parent.width - Style.space(16)
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        text: (tile.modelData.index < 9 ? (tile.modelData.index + 1) + ". " : "") + tile.modelData.window.title
                        color: tile.selected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                        font.family: Style.font.menuFamily
                        font.pixelSize: Style.font.body
                      }

                      MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: root.selectedIndex = tile.modelData.index
                        onClicked: root.focusWindow(tile.modelData.window)
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
