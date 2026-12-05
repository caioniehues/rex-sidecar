# Ideas not built yet

## Follow the agent's directory

The sidecar would move to each directory the agent terminal changes to, with
`terminal.pwd_changed` in a `rex do` script and `ya emit-to <id> cd <dir>`.
`rex.on` works only in `rex do` scripts, not in init.lua.

Blocked: the event needs the agent's shell to report its directory (OSC 7).
bash and sh on Omarchy do not, and `rex block call -b <block> pwd` returns `{}`.
Coding agents also stay in one directory, so the gain is small.

## Drag a file into any app

A mouse drag now sends `@path` to the agent only. yazi 26.9 can drag files out
of the terminal with the kitty drag-and-drop protocol (OSC 72), which the
sidecar replaces with its own drag (yazi/init.lua, `Root:drag`). Little Arms
0.1.2 has no OSC 72. Rex Rune 0.16.4 has it, but its drag source is X11 only
(`platform/x11/drag_source` in the binary), so it would need XWayland.

## Test the pickers

`Sidecar: Changed Files` and `Sidecar: Recent Files` use `rex.ui.pick`,
which needs a client, so tests/send-scenario.sh covers only the scripts they
call (rex-sidecar-recent, rex-sidecar-open, rex-sidecar-copy).
