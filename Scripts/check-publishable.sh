#!/bin/sh
# Fails if Git would publish a document, picture, font or archive the project does not own or may not redistribute.
# SPDX-License-Identifier: GPL-3.0-or-later
cd "$(dirname "$0")/.." || exit 1
found=$(git ls-files --cached --others --exclude-standard |
    grep -iE '\.(pdf|jpe?g|png|gif|webp|heic|tiff?|ttf|otf|zip|dmg|mp3|mp4|mov)$|(^|/)(library|catalog)\.json$' |
    grep -vE '^App/Resources/Assets\.xcassets/AppIcon\.appiconset/|^App/Resources/Fonts/LibreFranklin\.ttf$|^docs/screenshots/(game-table|dice|cards)\.png$')
# A picture or document saved without its extension is still one.
hidden=$(git ls-files --cached --others --exclude-standard |
    while IFS= read -r f; do
        case "$f" in (*.png|*.ttf) continue ;; esac
        [ -f "$f" ] && file -b --mime-type "$f" | grep -qE '^(image|audio|video|font)/|pdf|zip' && echo "$f"
    done)
found=$(printf '%s\n%s' "$found" "$hidden" | sed '/^$/d')
if [ -n "$found" ]; then
    echo "Not publishable:"
    echo "$found"
    exit 1
fi
echo "Publishable: only the program, its icon, its bundled open font and its screenshots."
