.pragma library

// Pure helpers for the SSH connection widget. Commands are always built as
// argv arrays and never pass through a shell.

var MAX_HOST_LENGTH = 128
var MAX_MESSAGE_LENGTH = 200
var MAX_HOSTS = 50

// A connection name is a Host alias or [user@]host[:port-less]. Anything that
// could be read as an ssh option (leading "-") or a ControlPath token ("%")
// is rejected.
function validHost(host) {
  if (typeof host !== "string") return false
  if (host.length === 0 || host.length > MAX_HOST_LENGTH) return false
  if (host.charAt(0) === "-") return false
  return /^[A-Za-z0-9_.@-]+$/.test(host)
}

function addHost(list, host) {
  if (list.length < MAX_HOSTS && validHost(host) && list.indexOf(host) === -1) list.push(host)
}

// Host aliases from an ssh config file: every name on a "Host" line that is
// not a pattern (*, ?, !). Include directives are not followed.
function parseSshConfigHosts(text) {
  var hosts = []
  var lines = String(text || "").split(/\r?\n/)
  for (var i = 0; i < lines.length; i++) {
    var m = /^\s*Host(?:\s*=\s*|\s+)(.+)$/i.exec(lines[i])
    if (!m) continue
    var names = m[1].replace(/#.*$/, "").trim().split(/\s+/)
    for (var j = 0; j < names.length; j++) {
      var name = names[j].replace(/^"|"$/g, "")
      if (/[*?!]/.test(name)) continue
      addHost(hosts, name)
    }
  }
  return hosts
}

// The optional "hosts" setting: an array or a comma/space separated string.
function parseHostList(value) {
  var items = Array.isArray(value) ? value : String(value || "").split(/[\s,]+/)
  var hosts = []
  for (var i = 0; i < items.length; i++) addHost(hosts, String(items[i]).trim())
  return hosts
}

// A host can run as a background connection only when its ssh config gives
// it a control master and socket, which -O check and -O exit talk to. Reads
// the output of `ssh -G <host>`.
function isBackgroundCapable(resolved) {
  var master = "", path = ""
  var lines = String(resolved || "").split(/\r?\n/)
  for (var i = 0; i < lines.length; i++) {
    var m = /^(\S+)\s+(.*)$/.exec(lines[i].trim())
    if (!m) continue
    var key = m[1].toLowerCase()
    if (key === "controlmaster") master = m[2].trim().toLowerCase()
    else if (key === "controlpath") path = m[2].trim()
  }
  return ["yes", "auto", "ask", "autoask", "true"].indexOf(master) !== -1
    && path !== "" && path.toLowerCase() !== "none"
}

function resolveCommand(host) {
  return ["ssh", "-G", host]
}

// Connection, check and exit all go through the host's own ssh config, which
// must define ControlMaster/ControlPath for -O check and -O exit to find it.
function connectCommand(host) {
  return ["ssh", "-fN", host]
}

function checkCommand(host) {
  return ["ssh", "-O", "check", host]
}

function exitCommand(host) {
  return ["ssh", "-O", "exit", host]
}

// Command output is untrusted: keep the last meaningful line, strip anything
// markup-shaped or non-printable, and bound its length before it reaches a
// tooltip or notification.
function cleanMessage(text) {
  var lines = String(text || "").split(/\r?\n/).map(function(l) { return l.trim() })
    .filter(function(l) { return l.length > 0 })
  var line = lines.length > 0 ? lines[lines.length - 1] : ""
  line = line.replace(/[<>&"'`]/g, "").replace(/[\u0000-\u001f\u007f]/g, "")
  if (line.length > MAX_MESSAGE_LENGTH) line = line.substring(0, MAX_MESSAGE_LENGTH - 1) + "…"
  return line
}
