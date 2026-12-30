#!/usr/bin/env bash
# E63.1 闸跑批器(主人12-21案: 容器闸本地误跑exit124反复出现): 按环境分组, 一条命令全回归。
# 用法: ./run_gates.sh [--container-only|--local-only]
cd "$(dirname "$0")"
GODOT="$HOME/godot/Godot_v4.7.1"

# 纯逻辑闸(本地headless可靠)
LOCAL="smoke check_tables smoke_presentation smoke_e52b smoke_equip smoke_equip_ui smoke_growth smoke_stats smoke_moves smoke_combo smoke_hits smoke_wuxing smoke_wuxing_status smoke_status smoke_walk smoke_foe_ai smoke_target_death smoke_mobility smoke_skin_pin smoke_lab_roundtrip smoke_e9 smoke_im smoke_save smoke_map smoke_e5 smoke_e7 smoke_e8 smoke_e59 smoke_feedback smoke_growth_pace smoke_player_feedback"
# 像素/渲染/音频依赖闸(必须容器xvfb; 本地跑=124假挂)
CONTAINER="smoke_input smoke_e48b smoke_e62 smoke_audio smoke_shadow"

fail=0
if [ "$1" != "--container-only" ]; then
	for g in $LOCAL; do
		NO_SAVE=1 timeout 240 "$GODOT" --headless --path . -s "res://scripts/core/$g.gd" > "/tmp/rg_$g.log" 2>&1
		e=$?
		line=$(grep -E 'RESULT|PASS|FAIL' "/tmp/rg_$g.log" | tail -1)
		printf "%-24s exit=%s %s\n" "$g" "$e" "$line"
		[ $e -ne 0 ] && fail=1
	done
fi
if [ "$1" != "--local-only" ]; then
	mkdir -p gate_logs
	for g in $CONTAINER; do
		timeout 1200 docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e NO_SAVE=1 \
			-v "$PWD":/w/game -v "$HOME/godot":/gt:ro -w /w/game godot-headless:latest \
			bash -c 'timeout -s KILL 1100 xvfb-run -a -s "-screen 0 1280x720x24" /gt/Godot_v4.7.1 --path /w/game --rendering-method gl_compatibility -s res://scripts/core/'"$g"'.gd > gate_logs/cg_'"$g"'.log 2>&1; grep -cE "RESULT PASS|SMOKE_.* PASS" gate_logs/'"cg_$g"'.log | grep -qv "^0$" || echo GATEFAIL >> gate_logs/cg_'"$g"'.log'
		e=$?
		v=$(grep -oE "RESULT PASS.*|SMOKE_[A-Z_]* PASS|GATEFAIL" "gate_logs/cg_$g.log" 2>/dev/null | tail -1)
		# 复跑制: 容器闸FAIL先隔离复跑一次(负载假FAIL家族: T21/T26案), 复跑绿则放行并标注
		if [ "$v" = "GATEFAIL" ] || [ -z "$v" ]; then
			echo "  [$g] 首跑红→隔离复跑(负载假FAIL甄别)..."
			timeout 900 docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e NO_SAVE=1 -v "$PWD":/w/game -v "$HOME/godot":/gt:ro -w /w/game godot-headless:latest bash -c 'timeout -s KILL 840 xvfb-run -a -s "-screen 0 1280x720x24" /gt/Godot_v4.7.1 --path /w/game --rendering-method gl_compatibility -s res://scripts/core/'"$g"'.gd > gate_logs/cg_'"$g"'.retry.log 2>&1'
			v=$(grep -oE "RESULT PASS.*|SMOKE_[A-Z_]* PASS" "gate_logs/cg_$g.retry.log" 2>/dev/null | tail -1)
			[ -n "$v" ] && v="$v(复跑过)"
		fi
		printf "%-24s exit=%s %s\n" "$g" "$e" "${v:-无判定}"
		{ [ $e -ne 0 ] || [ -z "$v" ] || [ "$v" = "GATEFAIL" ]; } && fail=1
	done
	docker rm -f $(docker ps -aq --filter "ancestor=godot-headless:latest" 2>/dev/null) 2>/dev/null
fi
[ $fail -eq 0 ] && echo "== ALL GATES PASS ==" || echo "== SOME GATE FAILED =="
exit $fail
