#!/bin/zsh
duelist_project_dir="${0:A:h}"

if ! command -v python3 >/dev/null 2>&1; then
  echo "请安装 Python 3.9 或更新版本后，再打开内容编辑器。"
  exit 1
fi

exec python3 "$duelist_project_dir/tools/content_editor/server.py" "$@"
