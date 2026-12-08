import QtQuick
import Quickshell.Io
import "Model.js" as Model

// One host's background connection. Lives outside the popup so connections
// keep being tracked while the popup is closed.
Item {
  id: conn
  visible: false

  property string host: ""
  property var strings: null

  // off | on | connecting | disconnecting | failed
  property string status: "off"
  property string lastError: ""
  readonly property bool busy: actionProcess.running || checkProcess.running
  // null until `ssh -G` has answered; only capable hosts are listed.
  property var capable: null
  readonly property bool pending: status === "connecting" || status === "disconnecting"

  function check() {
    if (capable !== true) return
    if (checkProcess.running || actionProcess.running) return
    checkProcess.command = Model.checkCommand(host)
    checkProcess.running = true
  }

  function toggle() {
    if (busy || capable !== true) return
    if (status === "on") {
      status = "disconnecting"
      actionProcess.command = Model.exitCommand(host)
    } else {
      status = "connecting"
      lastError = ""
      actionProcess.command = Model.connectCommand(host)
    }
    actionProcess.running = true
  }

  function notify(body) {
    if (notifyProcess.running) return
    notifyProcess.command = ["omarchy-notification-send", "-g", "\u{F0319}", strings.t("notify.title"), body]
    notifyProcess.running = true
  }

  function resolve() {
    if (resolveProcess.running) return
    resolveProcess.command = Model.resolveCommand(host)
    resolveProcess.running = true
  }

  Component.onCompleted: resolve()

  Process {
    id: resolveProcess
    running: false
    command: []
    stdout: StdioCollector { id: resolveStdout; waitForEnd: true }
    onExited: function(exitCode) {
      conn.capable = exitCode === 0 && Model.isBackgroundCapable(resolveStdout.text)
      conn.check()
    }
  }

  Process {
    id: checkProcess
    running: false
    command: []
    onExited: function(exitCode) {
      if (exitCode === 0) {
        conn.status = "on"
      } else if (conn.status === "on") {
        conn.status = "off"
        conn.notify(conn.strings.t("notify.dropped").arg(conn.host))
      } else if (conn.status !== "failed") {
        conn.status = "off"
      }
    }
  }

  Process {
    id: actionProcess
    running: false
    command: []
    stderr: StdioCollector { id: actionStderr; waitForEnd: false }
    onExited: function(exitCode) {
      var connecting = conn.status === "connecting"
      if (connecting && exitCode !== 0) {
        conn.lastError = Model.cleanMessage(actionStderr.text) || ("exit " + exitCode)
        conn.status = "failed"
        conn.notify(conn.strings.t("notify.failed").arg(conn.host).arg(conn.lastError))
        return
      }
      conn.status = "off"
      conn.check()
    }
  }

  Process { id: notifyProcess; running: false; command: [] }
}
