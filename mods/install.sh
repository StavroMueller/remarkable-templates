#!/usr/bin/env bash
# Install (or remove) the XOVI mods in mods/ on a reMarkable Paper Pro.
#
# Usage: mods/install.sh [host]            install every mods/*/*.qmd, plus the files in mods/<name>/app
#        mods/install.sh --remove [host]   remove them again
# Requires XOVI with qt-resource-rebuilder on the device. host defaults to 10.11.99.1 (USB).
set -euo pipefail

REMOVE=0
if [ "${1:-}" = "--remove" ]; then REMOVE=1; shift; fi
HOST="${1:-10.11.99.1}"
QMD_DIR=/home/root/xovi/exthome/qt-resource-rebuilder
DIR="$(cd "$(dirname "$0")" && pwd)"
shopt -s nullglob
qmds=("$DIR"/*/*.qmd)

if [ $REMOVE -eq 1 ]; then
  names=""
  for q in "${qmds[@]}"; do names="$names $QMD_DIR/rmt-$(basename "$q")"; done
  ssh "root@$HOST" "rm -f $names && systemctl reset-failed xochitl; systemctl restart xochitl"
  echo "Removed. Your data in /home/root/.local/share/todo-tags and /home/root/.local/share/mannequin was kept."
  exit 0
fi

ssh "root@$HOST" "mkdir -p /home/root/.local/share/todo-tags"
for q in "${qmds[@]}"; do
  scp -q "$q" "root@$HOST:$QMD_DIR/rmt-$(basename "$q")"
  echo "installed $(basename "$q")"
done
# A mod's app/ folder holds files it loads at run time; they go to ~/.local/share/<name>
for app in "$DIR"/*/app; do
  name="$(basename "$(dirname "$app")")"
  ssh "root@$HOST" "mkdir -p /home/root/.local/share/$name"
  scp -q "$app"/* "root@$HOST:/home/root/.local/share/$name/"
  echo "installed $name app files"
done
# reset-failed: xochitl allows only 4 starts per 10 min; hitting that makes the tablet reboot
ssh "root@$HOST" "systemctl reset-failed xochitl; systemctl restart xochitl"
echo "Restarted the notes app."
