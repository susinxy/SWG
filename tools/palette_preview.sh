#!/bin/bash
# 色板预览器: 一条命令出"色板×场景"对图(美术改完gpl→import→preview→看图, 零代码)
cd "$(dirname "$0")/.."
timeout 500 docker run --rm --user $(id -u):$(id -g) -e HOME=/tmp -v "$PWD":/w/game -v "$HOME/godot":/gt:ro -v /tmp:/tmp -w /w/game godot-headless:latest bash -c 'timeout -s KILL 480 xvfb-run -a -s "-screen 0 1280x720x24" /gt/Godot_v4.7.1 --path /w/game -s /tmp/probe_shots4.gd > /tmp/prev.log 2>&1; grep -c SHOT /tmp/prev.log'
docker ps -aq --filter "ancestor=godot-headless:latest" | xargs -r docker rm -f >/dev/null 2>&1
python3 tools/palette_preview.py
