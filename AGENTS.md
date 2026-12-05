# rex-sidecar

- **Checks**: `tests/check.sh` runs shellcheck and `luac -p` in a second; the pre-commit hook (`git config core.hooksPath hooks`) and CI run it. `tests/send-scenario.sh` drives a real local Rex server: about a minute, a temporary Rex session, and the clipboard changes until the test exits and restores it.
- **yazi overrides**: `yazi/init.lua` replaces methods of yazi's preset components (`Entity`, `Root`, `Header`, `Linemode`). Read their source in `yazi-plugin/preset/components/` of github.com/sxyazi/yazi at the tag that `yazi --version` prints; the yazi docs stop short of the mouse methods.
- **Rex Lua**: https://www.superlogical.com/rex/docs/reference/lua.md lists which calls work at config load and which later. Bind keys to functions, as `M.setup` in `init.lua` does.
- **Scenario helpers**: `rex capture --format html` keeps colours. `pids_in` finds a block's processes through `REX_BLOCK`, because the terminal `process` call returns nil for sidecar blocks.
- **Key presses** in a Rex client come from the user: ask them to press the key, and read the binding with `rex keymap --json`.
