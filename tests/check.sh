#!/bin/sh
# Static checks, fast and without a Rex server: shellcheck on the shell
# scripts, and a Lua compile of the Rex and yazi config.
# The behaviour test is tests/send-scenario.sh; it needs a running Rex server.
set -eu
cd "$(dirname "$0")/.."

shellcheck -S warning bin/* install.sh uninstall.sh tests/*.sh

luac=$(command -v luac5.4 || command -v luac)
for f in init.lua yazi/init.lua; do
  "$luac" -p "$f"
done
echo "check: ok"
