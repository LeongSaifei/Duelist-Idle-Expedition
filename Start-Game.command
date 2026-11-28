#!/bin/zsh
# Double-click in Finder to run the project in its own game window.
duelist_project_dir="${0:A:h}"
godot_bin=/Applications/Godot.app/Contents/MacOS/Godot
echo "正在检查游戏资源…"
"$godot_bin" --headless --path "$duelist_project_dir" --import || exit $?
exec "$godot_bin" --path "$duelist_project_dir" "$@"
