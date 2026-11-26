#!/bin/bash
exec >> /tmp/v226ship.log 2>&1
cd /home/susinxy/.openclaw/workspace-aseprite/game
echo "=== $(date +%H:%M) ==="
timeout 1500 /home/susinxy/godot/Godot_v4.7.1 --headless --path . --export-release "Windows Desktop" build/jianghu_v226.exe > /tmp/e226e.log 2>&1
echo "EXIT=$?"
md5sum build/jianghu_v226.exe | cut -c1-12
python3 tools/verify_artifact.py build/jianghu_v226.exe --baseline build/jianghu_v224.exe 2>&1 | tail -1
cp build/jianghu_v226.exe /home/susinxy/.openclaw/workspace-aseprite/pixel-studio/workshop-sync/20-review/jianghu-playable/ && rm -f /home/susinxy/.openclaw/workspace-aseprite/pixel-studio/workshop-sync/20-review/jianghu-playable/jianghu_v185.exe
echo V226SHIP_DONE
