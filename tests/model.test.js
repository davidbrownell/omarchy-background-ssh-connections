// Run: node tests/model.test.js
const fs = require("fs")
const path = require("path")
const vm = require("vm")
const assert = require("assert")

const src = fs.readFileSync(path.join(__dirname, "..", "Model.js"), "utf8").replace(/^\.pragma library\s*/, "")
const M = {}
vm.runInNewContext(src, M)

// Host validation
assert.ok(M.validHost("work-server"))
assert.ok(M.validHost("user@example.com"))
assert.ok(!M.validHost(""))
assert.ok(!M.validHost("-oProxyCommand=touch /tmp/x"))
assert.ok(!M.validHost("host; rm -rf ~"))
assert.ok(!M.validHost("host%h"))
assert.ok(!M.validHost("a".repeat(129)))
assert.ok(!M.validHost(null))

// Commands are argv arrays ending in the host
assert.strictEqual(JSON.stringify(M.connectCommand("h")), JSON.stringify(["ssh", "-fN", "h"]))
assert.strictEqual(JSON.stringify(M.checkCommand("h")), JSON.stringify(["ssh", "-O", "check", "h"]))
assert.strictEqual(JSON.stringify(M.exitCommand("h")), JSON.stringify(["ssh", "-O", "exit", "h"]))

// ssh config parsing
const cfg = `
Host work-server
  HostName server.example.com
Host *
  ControlMaster auto
Host web db # two aliases
host=lower
Host *.example.com !bad
Host -oProxyCommand=evil
  HostName ignored
`
assert.strictEqual(JSON.stringify(M.parseSshConfigHosts(cfg)), JSON.stringify(["work-server", "web", "db", "lower"]))
assert.strictEqual(M.parseSshConfigHosts("").length, 0)
let many = ""; for (let i = 0; i < 80; i++) many += "Host h" + i + "\n"
assert.strictEqual(M.parseSshConfigHosts(many).length, 50)

// hosts setting
assert.strictEqual(JSON.stringify(M.parseHostList("a, b c,,a")), JSON.stringify(["a", "b", "c"]))
assert.strictEqual(JSON.stringify(M.parseHostList(["x", "-bad", "y"])), JSON.stringify(["x", "y"]))
assert.strictEqual(M.parseHostList("").length, 0)
assert.strictEqual(M.parseHostList(undefined).length, 0)

// Background capability from ssh -G output
assert.ok(M.isBackgroundCapable("user x\ncontrolmaster auto\ncontrolpath /home/x/.ssh/cm-%n\n"))
assert.ok(M.isBackgroundCapable("controlmaster true\ncontrolpath /tmp/s"))
assert.ok(!M.isBackgroundCapable("controlmaster false\ncontrolpath /tmp/s"))
assert.ok(!M.isBackgroundCapable("controlmaster auto\ncontrolpath none"))
assert.ok(!M.isBackgroundCapable("controlmaster auto\n"))
assert.ok(!M.isBackgroundCapable(""))

// Markup-shaped output is neutralized
const evil = M.cleanMessage('noise\n<img src="https://example.invalid/tracker">\n')
assert.ok(!/[<>"]/.test(evil), evil)
assert.strictEqual(M.cleanMessage("ssh: connect to host x port 22: Connection refused\n"),
  "ssh: connect to host x port 22: Connection refused")
assert.ok(M.cleanMessage("x".repeat(500)).length <= 200)
assert.strictEqual(M.cleanMessage(""), "")

console.log("ok")
