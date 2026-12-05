# Omarchy renders this template into ~/.local/state/omarchy/current/theme/
# yazi-sidecar.toml each time a theme is applied. install.sh links that file
# to yazi/theme.toml, so a new sidecar opens in the current theme's colours.

[mgr]
cwd             = { fg = "{{ accent }}" }
find_keyword    = { fg = "{{ yellow }}", bold = true }
find_position   = { fg = "{{ magenta }}" }
marker_selected = { fg = "{{ accent }}", bg = "{{ accent }}" }
count_selected  = { fg = "{{ background }}", bg = "{{ accent }}" }
border_style    = { fg = "{{ muted }}" }

[indicator]
current = { fg = "{{ selection_foreground }}", bg = "{{ selection_background }}" }

[filetype]
rules = [
  { url = "*/", fg = "{{ blue }}" },
  { mime = "image/*", fg = "{{ magenta }}" },
  { url = "*", fg = "{{ foreground }}" },
]
