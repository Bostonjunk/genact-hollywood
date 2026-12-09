#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GENACT_BIN="$SCRIPT_DIR/genact"
SESSION="genact-hollywood"
DELAY=15
PANES=8
SPEED_MIN=1
SPEED_MAX=3
EXCLUDE_MODULES=("simcity" "terraform")

# Load and filter modules
mapfile -t RAW_MODULES < <("$GENACT_BIN" -l | awk 'NR>1 {print $1}' | sed 's/,$//')
MODULES=()
for mod in "${RAW_MODULES[@]}"; do
    skip=false
    for ex in "${EXCLUDE_MODULES[@]}"; do
        [[ "$mod" == "$ex" ]] && skip=true && break
    done
    [ "$skip" = false ] && MODULES+=("$mod")
done

get_random_cmd() {
    local m1=${MODULES[$RANDOM % ${#MODULES[@]}]}
    local m2=${MODULES[$RANDOM % ${#MODULES[@]}]}
    local m3=${MODULES[$RANDOM % ${#MODULES[@]}]}
    local spd=$((RANDOM % (SPEED_MAX - SPEED_MIN + 1) + SPEED_MIN))
    echo "'$GENACT_BIN' -s $spd -m $m1 -m $m2 -m $m3"
}

randomize_grid() {
    pkill -9 -x "genact" >/dev/null 2>&1
    tmux kill-pane -a -t "$SESSION:main.0" 2>/dev/null

    tmux split-window -h -l 50% -t "$SESSION:main.0"
    tmux split-window -v -l 50% -t "$SESSION:main.0"
    tmux split-window -v -l 50% -t "$SESSION:main.2"

    for i in 3 2 1 0; do
        if [ $((RANDOM % 2)) -eq 0 ]; then
            tmux split-window -h -l 50% -t "$SESSION:main.$i"
        else
            tmux split-window -v -l 50% -t "$SESSION:main.$i"
        fi
    done

    sleep 0.1

    for i in {0..7}; do
        cmd=$(get_random_cmd)
        tmux send-keys -t "$SESSION:main.$i" "clear && $cmd" C-m
    done
}

if [ "$1" == "--redraw" ]; then
    randomize_grid
    exit 0
fi

tmux kill-session -t "$SESSION" 2>/dev/null
tmux new-session -d -s "$SESSION" -n "main" -x 200 -y 50
tmux set-option -t "$SESSION" status off

SELF_PATH="$SCRIPT_DIR/$(basename "${BASH_SOURCE[0]}")"
tmux bind-key -n r run-shell -b "'$SELF_PATH' --redraw"
tmux bind-key -n q kill-session -t "$SESSION"

randomize_grid

(
    while tmux has-session -t "$SESSION" 2>/dev/null; do
        sleep "$DELAY"
        tmux has-session -t "$SESSION" 2>/dev/null && randomize_grid
    done
) &
LOOP_PID=$!

tmux attach-session -t "$SESSION"

kill "$LOOP_PID" 2>/dev/null
pkill -9 -x "genact" >/dev/null 2>&1
tmux kill-session -t "$SESSION" 2>/dev/null
