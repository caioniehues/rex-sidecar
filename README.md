# rex-sidecar

A mouse-friendly file explorer and viewer for [Rex](https://www.superlogical.com/rex), the terminal multiplexer by [Superlogical](https://www.superlogical.com).

Press `Cmd+Shift+E` (`Super+Alt+E` on Linux). A sidebar opens in the current directory. Click a file
to read it next to the sidebar, then press `@` to type it into your coding
agent's prompt.

![rex-sidecar in Rex](docs/screenshot.png)

## Install

Install Rex first by following the [Rex installation guide](https://www.superlogical.com/rex/docs/installation). Then run:

```sh
curl -fsSL https://raw.githubusercontent.com/geminixiang/rex-sidecar/main/install.sh | sh
```

The installer uses Homebrew to add `yazi`, `bat`, and `jq` if they are missing.
`delta` is used for diffs when it is installed. These are optional too: `glow`
(Markdown), `chafa` (images), `ripdrag` (`D`), and `wl-copy` on Wayland. Run
the same command again to update.

## Usage

| Key | Where | What it does |
| --- | --- | --- |
| `Cmd+Shift+E` (Linux: `Super+Alt+E`) | any terminal | Open the sidecar next to it, or close it |
| `Cmd+Shift+Y` (Linux: `Super+Alt+Y`) | any terminal | Pick a changed file: show its diff, or send `@path` / `@path:line` |
| click / `Enter` | sidecar | Read the file in a viewer pane (`bat`, else `less`; Markdown with `glow`; images with `chafa`); `q` closes it |
| `Space` | sidecar | Select files |
| `@` | sidecar | Type the selected files as `@path` into the agent and copy them |
| Sidecar: Recent Files | command palette | Pick a file changed in the last hour (git-ignored files left out): view it, or send `@path` |
| `D` | sidecar | Open a drag window ([ripdrag](https://github.com/nik012003/ripdrag)) with the selected files; drop them on the agent pane or any app |
| drag a file to the agent | sidecar | Release on or past the sidecar's right edge to type `@path` (or the selected files) into the agent's prompt |
| click `‹ path` | sidecar | Go up a level |

`@` and **Send** type into the terminal the sidecar was opened from and do not
press Enter, so you can add to the message before sending it. If that terminal
is gone, the text is only copied.

The sidecar and the changes list use the directory of the terminal at the time
you open them. Paths are relative to it, as coding agents expect.

## Configure

On Linux the default keys use Alt instead of Shift, because window managers
such as Hyprland (Omarchy) keep `Super+Shift+E` and `Super+Shift+Y`.

Add options to the `setup` call in `~/.config/rex/init.lua`. For example, `key`
changes the shortcut:

```lua
require("rex-sidecar").setup{
  key = "cmd+shift+e",
  changes_key = "cmd+shift+y",
  sidebar_ratio = 0.2,
  viewer_ratio = 70,
}
```

## Omarchy

On [Omarchy](https://omarchy.org) the installer links a theme template into
`~/.config/omarchy/themed/`. Each `omarchy theme set` then writes the sidecar
colours, and the next sidecar opens in the new theme.

## Why it works this way

- The agent is the terminal you opened the sidecar from. Rex keeps that block's
  ID, so text never lands in another pane.
- Nothing is sent with Enter. Typing into a prompt joins whatever is already
  there, and you decide when it goes.
- The viewer is a plain pager. An editor in read-only mode was slow to start
  and needed its own keys.

## Uninstall

```sh
sh ~/.config/rex/rex-sidecar/uninstall.sh
```

## Acknowledgements

Thanks to [Superlogical](https://www.superlogical.com) for building
[Rex](https://www.superlogical.com/rex), a great terminal multiplexer. Its Lua
config and open API made this project possible.

rex-sidecar is a community project. Superlogical does not maintain or endorse it.

## License

MIT
