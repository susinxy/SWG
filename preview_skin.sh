#!/bin/bash
# 美术自助验证: ./preview_skin.sh <glb路径> [体型] [朝向角]
# 出一段6秒战斗片(该角色追击+出拳), 不需要懂任何代码
GLB=${1:?用法: ./preview_skin.sh res://art/units/xxx.glb [scale] [yaw]}
SC=${2:-1.0}
YW=${3:-0}
NAME=$(basename "$GLB" .glb)
cd "$(dirname "$0")"
rm -rf shots/hit
docker rm -f skinprev >/dev/null 2>&1
docker run -d --name skinprev --user $(id -u):$(id -g) -e HOME=/tmp -e DEMO=hitn \
  -v "$PWD:/w/game" -v ~/godot/Godot_v4.7.1:/gt/godot:ro godot-headless:latest \
  sh -c "Xvfb :99 -screen 0 640x360x24 & sleep 3; DISPLAY=:99 timeout 40 /gt/godot --path /w/game res://scenes/m0.tscn -- --skin=$GLB --sk_scale=$SC --sk_yaw=$YW >/tmp/o.log 2>&1" >/dev/null
sleep 35
docker rm -f skinprev >/dev/null 2>&1
N=$(ls shots/hit 2>/dev/null | grep -c "\.png$")
if [ "$N" -gt 30 ]; then
  ffmpeg -y -f image2 -framerate 20 -pattern_type glob -i "shots/hit/f*.png" \
    -c:v libx264 -pix_fmt yuv420p -movflags faststart -crf 20 "shots/preview_${NAME}.mp4" 2>/dev/null
  rm -rf shots/hit; echo "✅ 验证片: shots/preview_${NAME}.mp4 (体型$SC 朝向$YW)"
else
  echo "❌ 渲染帧不足($N), 检查 glb 路径或体型参数"
fi
