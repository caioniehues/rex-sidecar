# Ideas not built yet

## Follow the agent's directory

The sidecar would move to each directory the agent terminal changes to, with
`terminal.pwd_changed` in a `rex do` script and `ya emit-to <id> cd <dir>`.
`rex.on` works only in `rex do` scripts, not in init.lua.

Blocked: the event needs the agent's shell to report its directory (OSC 7).
bash and sh on Omarchy do not, and `rex block call -b <block> pwd` returns `{}`.
Coding agents also stay in one directory, so the gain is small.

## Drag with the mouse

Start ripdrag when a file is dragged in the sidecar, as `D` does. yazi lists
`drag` in `mgr.mouse_events`, but its docs show no handler a component can
use for it.

## Test the pickers

`Sidecar: Changed Files` and `Sidecar: Recent Files` use `rex.ui.pick`,
which needs a client, so tests/send-scenario.sh covers only the scripts they
call (rex-sidecar-recent, rex-sidecar-open, rex-sidecar-copy).
