#!/usr/bin/env bash
# Soak test: start the city N times under a hard timeout and judge each run
# PASS, HANG or CRASH, keeping each log in soak_runs/. Finds the crashes that
# come and go (threads, timing). Method adapted from console-skill's
# console-tester (MIT). Usage: tools/soak.sh [runs] [frames]
GODOT=${GODOT:-/tmp/claude-0/godot/Godot_v4.7.2-stable_linux.x86_64}
RUNS=${1:-5}; FRAMES=${2:-900}
mkdir -p soak_runs; bad=0
for i in $(seq 1 "$RUNS"); do
  log="soak_runs/run_$i.log"
  timeout 180 "$GODOT" --headless --path . --quit-after "$FRAMES" res://scenes/city/world.tscn > "$log" 2>&1
  code=$?
  if [ $code -eq 124 ]; then v=HANG
  elif [ $code -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error|signal 11|Segmentation" "$log"; then v=CRASH
  else v=PASS; fi
  [ "$v" != PASS ] && bad=$((bad+1)) && grep -m3 -E "SCRIPT ERROR|ERROR" "$log"
  echo "run $i: $v"
done
echo "== soak: $bad of $RUNS runs failed"; exit $((bad > 0))
