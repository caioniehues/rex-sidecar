#!/bin/bash
# shellcheck disable=SC1010,SC2034  # "rex do" is a command; check() reads variables through eval
set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d "${TMPDIR:-/tmp}/rsc.XXXX")
FIX=$TMP/project
mkdir -p "$FIX/src"
printf 'a\nb\nc\n' > "$FIX/src/main.ts"
printf '# Project\n' > "$FIX/README.md"
git -C "$FIX" init -q && git -C "$FIX" add . && git -C "$FIX" -c user.email=t@t -c user.name=t commit -qm init
printf 'new\n' > "$FIX/notes.md"

# Rex terminals can lack WAYLAND_DISPLAY; use the compositor's socket.
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ -n "${XDG_RUNTIME_DIR:-}" ]; then
  for s in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do [ -S "$s" ] && { export WAYLAND_DISPLAY=${s##*/}; break; }; done
fi
paste() { if command -v pbpaste >/dev/null 2>&1; then pbpaste; else wl-paste -n; fi; }

# The scenario sends to the clipboard; keep the user's clipboard and give it back at exit.
save_clipboard() {
  if command -v pbpaste >/dev/null 2>&1; then pbpaste > "$TMP/clipboard"; return; fi
  CLIP_TYPE=$(wl-paste --list-types 2>/dev/null | head -1)
  [ -n "$CLIP_TYPE" ] && wl-paste -n -t "$CLIP_TYPE" > "$TMP/clipboard"
}
restore_clipboard() {
  [ -f "$TMP/clipboard" ] || return 0
  # wl-copy stays in the background to serve the clipboard; detach it from the caller's output.
  if command -v pbcopy >/dev/null 2>&1; then pbcopy < "$TMP/clipboard"; else wl-copy -t "$CLIP_TYPE" < "$TMP/clipboard" >/dev/null 2>&1; fi
}
CLIP_TYPE=
save_clipboard

S=$(rex new rex-sidecar-test -c "$FIX" --json -- sh -i | jq -r .session_id)
trap 'rex kill "$S" >/dev/null 2>&1; restore_clipboard; rm -rf "$TMP"' EXIT
A=$(rex block list -s "$S" --json | jq -r '.blocks[0].block_id')
sidecar() { rex block list -s "$S" --json | jq -r '.blocks[] | select(.label == "sidecar") | .block_id'; }
FAIL=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; FAIL=1; fi; }

rex do -s "$S" -b "$A" sidecar_open >/dev/null; sleep 3
Y=$(sidecar)
check "opens a sidecar" '[ -n "$Y" ]'
check "shows no status bar" '! rex capture -s "$S" -b "$Y" | grep -q " NOR "'
check "draws the hovered row without rounded caps" '! rex capture -s "$S" -b "$Y" | grep -qF -e $'"'"'\ue0b6'"'"' -e $'"'"'\ue0b4'"'"''
THEME=$HOME/.local/state/omarchy/current/theme
if [ -f "$THEME/colors.toml" ]; then
  accent=$(sed -n 's/^accent *= *"#\(......\)".*/\1/p' "$THEME/colors.toml")
  rgb=$(printf '%d, *%d, *%d' 0x${accent:0:2} 0x${accent:2:2} 0x${accent:4:2})
  check "colours the path with the Omarchy accent" 'rex capture --format html -s "$S" -b "$Y" | grep "&#8249;" | grep -qiE "#$accent|rgb\($rgb\)"'
fi

for k in j space space; do rex send-key -s "$S" -b "$Y" $k >/dev/null; sleep 0.3; done
rex send -s "$S" -b "$Y" '@' >/dev/null; sleep 2
line=$(rex capture -s "$S" -b "$A" | sed '/^[[:space:]]*$/d' | tail -1)
echo "agent prompt: $line"
check "types the selected files into the agent's prompt" '[[ "$line" == *"@notes.md @README.md "* ]]'
check "does not press Enter" '[ "$(rex capture -s "$S" -b "$A" | grep -c "@notes.md")" = 1 ]'
check "copies them" '[ "$(paste)" = "@notes.md @README.md " ]'

for k in escape g g; do rex send-key -s "$S" -b "$Y" $k >/dev/null; sleep 0.3; done
rex send -s "$S" -b "$Y" '@' >/dev/null; sleep 2
line=$(rex capture -s "$S" -b "$A" | sed '/^[[:space:]]*$/d' | tail -1)
check "sends a folder as @dir/" '[[ "$line" == *"@README.md @src/ " ]]'

rex do -s "$S" -b "$A" sidecar_open >/dev/null; sleep 1
check "the same key closes it" '[ -z "$(sidecar)" ]'

# The processes that run in block $1: Rex sets REX_BLOCK in each terminal.
pids_in() { grep -lsxF "REX_BLOCK=$1" --null-data /proc/[0-9]*/environ | cut -d/ -f3; }
cmdlines_in() { for p in $(pids_in "$1"); do tr '\0' ' ' < /proc/$p/cmdline; echo; done; }
block() { rex block list -s "$S" --json | jq -r --arg l "$1" '.blocks[] | select(.label == $l) | .block_id'; }
printf 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==' | base64 -d > "$FIX/pic.png"
rex do -s "$S" -b "$A" sidecar_open >/dev/null; sleep 3
Y=$(sidecar)
yazi_pid=$(for p in $(pids_in "$Y"); do [ "$(cat /proc/$p/comm)" = yazi ] && echo $p; done)
check "gives the sidecar the Wayland display" 'grep -qsz "^WAYLAND_DISPLAY=wayland-" /proc/$yazi_pid/environ'
if command -v ripdrag >/dev/null 2>&1; then
  rex send -s "$S" -b "$Y" 'D' >/dev/null; sleep 1
  check "D opens a drag window with the hovered folder" 'cmdlines_in "$Y" | grep -q "^ripdrag .*/src "'
  for p in $(pids_in "$Y"); do [ "$(cat /proc/$p/comm)" = ripdrag ] && kill $p; done
fi
rex send -s "$S" -b "$Y" '/pic' >/dev/null; sleep 0.3
rex send-key -s "$S" -b "$Y" enter >/dev/null; sleep 0.5
rex send-key -s "$S" -b "$Y" enter >/dev/null; sleep 2
V=$(block viewer)
check "opens an image in the viewer" '[ -n "$V" ]'
check "draws the image with chafa" 'cmdlines_in "$V" | grep -q chafa'

rex send -s "$S" -b "$Y" '/README' >/dev/null; sleep 0.3
rex send-key -s "$S" -b "$Y" enter >/dev/null; sleep 0.5
rex send-key -s "$S" -b "$Y" enter >/dev/null; sleep 2
V=$(block viewer)
check "renders Markdown with glow" 'cmdlines_in "$V" | grep -q "^glow "'

# Mouse: SGR reports with 1-based column and row; 32 marks a drag with the left button.
press()   { rex send -s "$S" -b "$Y" $'\e[<0;'"$1;$2M" >/dev/null; sleep 0.3; }
move()    { rex send -s "$S" -b "$Y" $'\e[<32;'"$1;$2M" >/dev/null; sleep 0.3; }
release() { rex send -s "$S" -b "$Y" $'\e[<0;'"$1;$2m" >/dev/null; sleep 1.5; }
close_viewers() { for b in $(block viewer); do rex block close -s "$S" "$b" >/dev/null; done; sleep 0.5; }
close_viewers
row=$(rex capture -s "$S" -b "$Y" | grep -n 'notes\.md' | head -1 | cut -d: -f1)
press 4 "$row"
check "a mouse press does not open the file" '[ -z "$(block viewer)" ]'
release 4 "$row"
check "a click opens the file when the button is released" '[ -n "$(block viewer)" ]'
close_viewers
prompt() { rex capture -s "$S" -b "$A" | sed '/^[[:space:]]*$/d' | tail -1; }
before=$(prompt)
press 4 "$row"; move 4 $((row + 1)); release 4 $((row + 1))
check "a drag that ends inside the sidecar opens and sends nothing" '[ -z "$(block viewer)" ] && [ "$(prompt)" = "$before" ]'
press 4 "$row"; move 20 "$row"; move 120 "$row"; release 200 "$row"
echo "agent prompt: $(prompt)"
check "dragging a file out past the right edge sends @path to the agent" '[[ "$(prompt)" == "$before""@notes.md " ]]'
check "and does not open it" '[ -z "$(block viewer)" ]'
row=$(rex capture -s "$S" -b "$Y" | grep -n ' src *$' | head -1 | cut -d: -f1)
press 4 "$row"; release 4 "$row"
check "a click on a folder enters it" 'rex capture -s "$S" -b "$Y" | head -1 | grep -q "project/src"'

touch -d '2 hours ago' "$FIX/src/main.ts"
printf 'ignored.log\n' > "$FIX/.gitignore" && touch "$FIX/ignored.log"
touch -d '10 minutes ago' "$FIX/README.md" && touch "$FIX/notes.md"
recent=$("$ROOT/bin/rex-sidecar-recent" "$FIX" | tr '\n' ' ')
echo "recent: $recent"
check "lists files changed in the last hour, newest first" '[[ "$recent" == *"notes.md "*"README.md "* ]]'
check "leaves out old and ignored files" '[[ "$recent" != *main.ts* && "$recent" != *ignored.log* ]]'
for b in $(block viewer); do rex block close -s "$S" "$b" >/dev/null; done; sleep 0.5
check "(setup) no viewer is open" '[ -z "$(block viewer)" ]'
env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" REX_BLOCK="$A" "$ROOT/bin/rex-sidecar-open" "$FIX/notes.md" >/dev/null; sleep 1
check "opens a viewer next to the agent from outside a terminal (Recent Files > View)" '[ -n "$(block viewer)" ]'

keys=$(rex keymap --json | jq -r '.bindings[] | select(.source | test("rex-sidecar")) | "\(.keys[0]) \(.action)"')
if [ "$(uname -s)" = Linux ]; then
  check "binds Super+Alt+E on Linux, where Hyprland takes Super+Shift+E" 'grep -qx "alt+cmd+e client.key.forward" <<< "$keys"'
  check "binds Super+Alt+Y on Linux" 'grep -qx "alt+cmd+y client.key.forward" <<< "$keys"'
fi

exit $FAIL
