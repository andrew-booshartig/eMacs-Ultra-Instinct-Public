#!/usr/bin/env bash
# Sync the live config from the parent folder into this Public repo, then
# (optionally) commit & push. Run it from anywhere:
#
#   ./Public/publish.sh            copy the latest config in
#   ./Public/publish.sh --push     copy, then commit & push to GitHub
#
# Only your editable config is copied. The ship-only files in this folder
# (install.sh, README.md, packages.lock.tsv, personal.el.example, .gitignore)
# are maintained here directly and are not touched.
set -euo pipefail

DEST="$(cd "$(dirname "$0")" && pwd)"   # this Public/ folder (the ship repo)
SRC="$(dirname "$DEST")"                # parent = your live ~/.config/emacs

FILES=(init.el abbrev_defs)
DIRS=(modules snippets assets)

for f in "${FILES[@]}"; do
  [ -e "$SRC/$f" ] && cp "$SRC/$f" "$DEST/$f"
done
for d in "${DIRS[@]}"; do
  [ -d "$SRC/$d" ] && rsync -a --delete --exclude='.DS_Store' --exclude='*~' \
      "$SRC/$d/" "$DEST/$d/"
done

echo "Synced config into $DEST"

if [ "${1:-}" = "--push" ]; then
  git -C "$DEST" add -A
  if git -C "$DEST" diff --cached --quiet; then
    echo "Nothing changed to publish."
  else
    git -C "$DEST" commit -m "${2:-Publish $(date '+%Y-%m-%d %H:%M')}"
    git -C "$DEST" push && echo "Pushed."
  fi
fi
