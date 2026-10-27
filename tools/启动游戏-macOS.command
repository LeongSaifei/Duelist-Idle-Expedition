#!/bin/zsh
# Double-click in Finder to run the project in its own game window.
duelist_project_dir="${0:A:h:h}"
exec /Applications/Godot.app/Contents/MacOS/Godot --path "$duelist_project_dir"
