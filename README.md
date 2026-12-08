# Background SSH Connections

An [Omarchy](https://omarchy.org) shell plugin that opens and closes background SSH connections from the bar.

Clicking the bar icon opens a popup listing the hosts in `~/.ssh/config` that can run in the background. Each row has a toggle: switching it on runs `ssh -fN <host>`, switching it off runs `ssh -O exit <host>`. Any number of hosts can be connected at once.

## Install

```bash
omarchy plugin add https://github.com/davidbrownell/omarchy-background-ssh-connections.git --enable
```

## Which hosts are listed

A host is listed when `ssh -G <host>` resolves it with connection sharing turned on, because `ssh -O check` and `ssh -O exit` talk to its control socket:

```
Host my-server
    HostName server.example.com
    ControlMaster auto
    ControlPath ~/.ssh/cm-%n
    ControlPersist yes
```

Hosts without `ControlMaster` and `ControlPath`, and wildcard entries such as `Host *`, are left out. Files pulled in with `Include` are not read. The list follows edits to `~/.ssh/config`.

Give each host its own `ControlPath`. Two aliases for the same server can otherwise resolve to the same socket. `%n` (the alias name) keeps them apart.

## Bar icon

| Icon | Meaning |
|---|---|
| Connected | At least one host is connected; the tooltip lists them |
| Pending | A host is connecting or disconnecting |
| Disconnected, urgent color | A connection failed and none are up |
| Disconnected, dimmed | Nothing is connected |

Left click opens the popup. Right click checks every host again.

While the popup is open or any host is connected, each host is checked with `ssh -O check` every 15 seconds. A connection that drops, or fails to start, raises a notification with ssh's error message.

## Settings

```bash
# Only list these hosts instead of every eligible one in ~/.ssh/config
omarchy bar set davidbrownell.omarchy-background-ssh-connections hosts "server-a, server-b"

# Seconds between checks (5 to 3600, default 15)
omarchy bar set davidbrownell.omarchy-background-ssh-connections refreshIntervalSec 30
```

## Limits

- The bar has no terminal, so ssh cannot prompt. Use key authentication with a key that has no passphrase or is loaded in an agent, and accept each host key once from a terminal first. Otherwise the connection fails with ssh's error.
- `ssh -fN` uses the host's own timeouts. Set `ConnectTimeout` in the host's config to keep an unreachable host from staying on "connecting…" for minutes.
- Host names are limited to letters, digits, `.`, `_`, `@` and `-`, and cannot start with `-`. Commands are passed to ssh directly, never through a shell.

## Tests

```bash
node tests/model.test.js
```

## License

MIT
