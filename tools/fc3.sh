#!/bin/bash
exec >> /tmp/fc3.log 2>&1
echo "=== $(date +%H:%M) ==="
cd /home/susinxy/.openclaw/workspace-aseprite/game
timeout 1500 docker run --rm --user $(id -u):$(id -g) -e HOME=/tmp \
  -v /home/susinxy/.openclaw/workspace-aseprite/game:/w/game \
  -v /home/susinxy/godot:/gt:ro -v /tmp:/tmp -w /w/game godot-headless:latest \
  bash -c 'timeout -s KILL 1480 xvfb-run -a -s "-screen 0 1280x720x24" /gt/Godot_v4.7.1 --path /w/game --rendering-method gl_compatibility -s /tmp/probe_floatcheck.gd 2>&1 | grep FC'
docker rm -f $(docker ps -aq --filter "ancestor=godot-headless:latest" 2>/dev/null) 2>/dev/null
echo FC3_DONE
