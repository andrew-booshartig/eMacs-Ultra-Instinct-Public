#!/usr/bin/env bash
# Installer for this Emacs configuration.
#
#   1. Clone this repo to ~/.config/emacs
#   2. Run ./install.sh
#   3. Open Emacs
#
# It reads packages.lock.tsv and fetches every package at its pinned commit
# into packages/ (which is gitignored, so it is not shipped with the repo).
# Safe to re-run: existing packages are updated to the pinned commit.
set -euo pipefail
cd "$(dirname "$0")"

LOCK="packages.lock.tsv"
DEST="packages"

[ -f "$LOCK" ] || { echo "error: $LOCK not found (run from the repo root)."; exit 1; }
command -v git >/dev/null || { echo "error: git is required."; exit 1; }
mkdir -p "$DEST"

ok=0 fail=0
while IFS=$'\t' read -r name url sha; do
  [ -z "${name:-}" ] && continue
  case "$name" in \#*) continue ;; esac        # allow # comment lines
  target="$DEST/$name"

  if [ -d "$target/.git" ]; then
    echo "↻ $name — updating"
    git -C "$target" fetch --quiet --tags origin || true
  else
    echo "⬇ $name — cloning $url"
    if ! git clone --quiet "$url" "$target"; then
      echo "  ✗ clone failed"; fail=$((fail+1)); continue
    fi
  fi

  if [ -n "${sha:-}" ] && [ "$sha" != "?" ]; then
    if git -C "$target" checkout --quiet "$sha" 2>/dev/null; then
      ok=$((ok+1))
    else
      echo "  ⚠ could not check out pinned commit $sha (using default branch)"
      ok=$((ok+1))
    fi
  else
    ok=$((ok+1))
  fi
done < "$LOCK"

echo
echo "Done: $ok package(s) ready${fail:+, $fail failed}."
[ "$fail" -eq 0 ] || { echo "Some packages failed — re-run ./install.sh to retry."; exit 1; }

# drag-stuff is loaded as source and its (eval-when-compile (require 'cl)) fires
# at startup, printing "Package cl is deprecated". Byte-compiling it makes that
# happen at compile time only, so startup stays clean. Harmless if emacs absent.
if [ -d "$DEST/drag-stuff" ] && command -v emacs >/dev/null; then
  echo "⚙ byte-compiling drag-stuff (silences the cl deprecation notice)"
  emacs -Q --batch -L "$DEST/drag-stuff" \
        -f batch-byte-compile "$DEST/drag-stuff/drag-stuff.el" 2>/dev/null || true
fi

cat <<'NOTE'

Next:
  • Open Emacs. Copy personal.el.example to personal.el to set your own
    workspace folders / org directory (personal.el is gitignored).
  • vterm needs a native module: if the terminal errors on first use,
    install cmake + libtool and let Emacs compile vterm-module.
NOTE
