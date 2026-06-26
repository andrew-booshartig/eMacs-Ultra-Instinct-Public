#!/usr/bin/env bash
# Regenerate packages.lock.tsv from the packages currently in packages/.
# Run this after you add, remove, or update a package, then commit the lock file.
# Records: <name> <https-clone-url> <full-commit-sha> — one package per line.
set -euo pipefail
cd "$(dirname "$0")"

# packages/ lives here for a consumer's clone, or one level up for the author
# (whose live packages sit in the parent ~/.config/emacs).
if   [ -d "packages" ];    then DEST="packages"
elif [ -d "../packages" ]; then DEST="../packages"
else echo "No packages/ directory found (looked here and in ..)."; exit 1
fi
OUT="packages.lock.tsv"

tmp="$(mktemp)"
for d in "$DEST"/*/; do
  [ -d "$d/.git" ] || continue                  # only real git checkouts
  name="$(basename "$d")"
  url="$(git -C "$d" config --get remote.origin.url)"
  url="${url/git@github.com:/https://github.com/}"   # ssh -> https so anyone can clone
  sha="$(git -C "$d" rev-parse HEAD)"
  printf '%s\t%s\t%s\n' "$name" "$url" "$sha" >> "$tmp"
done

sort "$tmp" > "$OUT"
rm -f "$tmp"
echo "Wrote $OUT ($(wc -l < "$OUT" | tr -d ' ') packages)."
