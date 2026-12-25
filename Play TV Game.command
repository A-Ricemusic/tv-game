#!/bin/zsh
# Double-click to play.
cd "${0:A:h}" || exit 1
GODOT=$(command -v godot || echo /opt/homebrew/bin/godot)
[[ -x $GODOT ]] || { echo "Godot 4.8 is needed: brew install godot"; exit 1; }
[[ -d .godot ]] || "$GODOT" --headless --path . --import
exec "$GODOT" --path .
