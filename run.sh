#!/bin/bash
# Prototype Draws in web technology. ./run.sh electron  or  ./run.sh webkit
cd "$(dirname "$0")"
[ -d web/node_modules ] || (cd web && npm install)
(cd web && npm run build >/dev/null) || exit 1
case "$1" in
  electron) [ -d shell-electron/node_modules ] || (cd shell-electron && npm install); shell-electron/node_modules/.bin/electron shell-electron ;;
  webkit) (cd shell-swift && swift build -c release >/dev/null) && shell-swift/.build/release/DrawsShell ;;
  *) echo "./run.sh electron | webkit" ;;
esac
