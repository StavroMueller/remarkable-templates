#!/usr/bin/env bash
# Copy the built templates to a reMarkable Paper Pro over SSH and restart the UI.
#
# Usage: ./install.sh [host]
#   host defaults to 10.11.99.1 (the device over USB). Use your Wi-Fi IP or an
#   ~/.ssh/config alias otherwise. Requires developer mode + SSH on the device.
set -euo pipefail

HOST="${1:-10.11.99.1}"
DEST=/home/root/.local/share/remarkable/xochitl
DIR="$(cd "$(dirname "$0")" && pwd)"

shopt -s nullglob
files=("$DIR"/dist/*.template "$DIR"/dist/*.metadata "$DIR"/dist/*.content)
if [ ${#files[@]} -eq 0 ]; then
  echo "Nothing in dist/. Run: python3 build.py" >&2
  exit 1
fi

echo "Copying ${#files[@]} files to root@$HOST:$DEST"
scp "${files[@]}" "root@$HOST:$DEST/"
echo "Restarting the reMarkable UI"
ssh "root@$HOST" "systemctl restart xochitl"
echo "Done. Look for the templates under the Productivity category."
