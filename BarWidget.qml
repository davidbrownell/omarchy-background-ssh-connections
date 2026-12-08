import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

BarWidget {
  id: root
  moduleName: "davidbrownell.omarchy-background-ssh-connections"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property var configuredHosts: Model.parseHostList(setting("hosts", ""))
  readonly property int refreshIntervalSec: Math.max(5, Number(setting("refreshIntervalSec", 15)) || 15)
  property var sshConfigHosts: []
  readonly property var hosts: configuredHosts.length > 0 ? configuredHosts : sshConfigHosts

  property var allConnections: []
  readonly property var connections: allConnections.filter(function(c) { return c.capable === true })
  readonly property var connectedHosts: connections.filter(function(c) { return c.status === "on" })
    .map(function(c) { return c.host })
  readonly property bool anyPending: connections.some(function(c) { return c.pending })
  readonly property bool anyFailed: connections.some(function(c) { return c.status === "failed" })

  property bool popupOpen: false
  function close() { popupOpen = false }

  Translations { id: catalog; directory: Qt.resolvedUrl("i18n") }

  FileView {
    path: Quickshell.env("HOME") + "/.ssh/config"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var parsed = Model.parseSshConfigHosts(text())
      if (JSON.stringify(parsed) !== JSON.stringify(root.sshConfigHosts)) root.sshConfigHosts = parsed
    }
    onLoadFailed: root.sshConfigHosts = []
  }

  Instantiator {
    id: instantiator
    model: root.hosts
    delegate: Connection {
      required property var modelData
      host: modelData
      strings: catalog
    }
    onObjectAdded: root.rebuildConnections()
    onObjectRemoved: root.rebuildConnections()
  }

  function rebuildConnections() {
    var result = []
    for (var i = 0; i < instantiator.count; i++) {
      var c = instantiator.objectAt(i)
      if (c) result.push(c)
    }
    allConnections = result
  }

  // Re-reads each host's ssh config too, so a host gaining or losing
  // ControlMaster shows up or disappears.
  function checkAll() {
    for (var i = 0; i < allConnections.length; i++) allConnections[i].resolve()
  }

  onPopupOpenChanged: if (popupOpen) checkAll()

  // Polls only while the popup is open or something is connected.
  Timer {
    interval: root.refreshIntervalSec * 1000
    repeat: true
    running: root.connections.length > 0 && (root.popupOpen || root.connectedHosts.length > 0)
    onTriggered: root.checkAll()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.anyPending ? "\u{F031A}"
        : root.connectedHosts.length > 0 ? "\u{F0318}"
        : "\u{F0319}"
    active: root.anyFailed && root.connectedHosts.length === 0 && !root.anyPending
    dimmed: root.connectedHosts.length === 0 && !root.anyPending && !root.anyFailed
    tooltipText: root.connectedHosts.length > 0
        ? catalog.tn("tooltip.connected", root.connectedHosts.length).arg(root.connectedHosts.join(", "))
        : catalog.t("tooltip.none")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.checkAll()
      else root.popupOpen = !root.popupOpen
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(260))
    contentHeight: popup.fittedContentHeight(column.implicitHeight, Style.space(420))

    Flickable {
      anchors.fill: parent
      contentHeight: column.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: column
        width: parent.width
        spacing: Style.space(4)

        Text {
          textFormat: Text.PlainText
          text: catalog.t("popup.title")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
          bottomPadding: Style.space(4)
        }

        Text {
          visible: root.connections.length === 0
          width: parent.width
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          text: catalog.t("popup.empty")
          color: Commons.Color.popups.text
          opacity: 0.7
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Repeater {
          model: root.connections
          // A popup menu row (same height, hover fill and padding as
          // PopupMenuRow) with a toggle pill in place of the checkmark. The
          // whole row takes the click; the pill only shows the state.
          delegate: Rectangle {
            id: row
            required property var modelData

            width: parent ? parent.width : 0
            height: Style.spacing.popupRowHeight
            radius: Style.cornerRadius
            color: rowMouse.containsMouse ? Style.hoverFill : "transparent"

            Text {
              anchors.verticalCenter: parent.verticalCenter
              anchors.left: parent.left
              anchors.leftMargin: Style.spacing.controlPaddingX
              anchors.right: pill.left
              anchors.rightMargin: Style.spacing.controlPaddingX
              elide: Text.ElideRight
              textFormat: Text.PlainText
              text: row.modelData.status === "on" || row.modelData.status === "off"
                  ? row.modelData.host
                  : catalog.t("row." + row.modelData.status).arg(row.modelData.host)
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }

            ToggleSwitch {
              id: pill
              anchors.verticalCenter: parent.verticalCenter
              anchors.right: parent.right
              anchors.rightMargin: Style.spacing.controlPaddingX
              // On while connected, and while connecting so the knob moves
              // the moment the row is clicked; off while disconnecting.
              checked: row.modelData.status === "on" || row.modelData.status === "connecting"
              busy: row.modelData.busy
              interactive: false
              trackHeight: Math.round(Style.font.body * 1.2)
              foreground: Commons.Color.popups.text
            }

            MouseArea {
              id: rowMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: row.modelData.toggle()
            }
          }
        }
      }
    }
  }
}
