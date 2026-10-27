#!/bin/sh
# Prefer a project virtualenv, then the desktop's bundled Python, then system Python.
set -eu
sprite_root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
sprite_job="$sprite_root/tools/sprite_cleanup/cleanup.py"
if [ "${1:-}" = "--hd" ]; then
    shift
    sprite_job="$sprite_root/tools/sprite_cleanup/build_hd.py"
elif [ "${1:-}" = "--tone" ]; then
    shift
    sprite_job="$sprite_root/tools/sprite_cleanup/grade_hd.py"
fi
for sprite_python in "${SPRITE_CLEANUP_PYTHON:-}" "$sprite_root/.tools/sprite-cleanup/bin/python3" "$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/bin/python3" python3; do
    if [ -n "$sprite_python" ] && "$sprite_python" -c 'import PIL, numpy' >/dev/null 2>&1; then
        exec "$sprite_python" "$sprite_job" "$@"
    fi
done
printf '%s\n' 'Missing Pillow/numpy. Install with:' 'python3 -m venv .tools/sprite-cleanup' '.tools/sprite-cleanup/bin/pip install -r tools/sprite_cleanup/requirements.txt' >&2
exit 1
