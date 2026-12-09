#!/usr/bin/env bash

# ==========================================
# DEFAULT CONFIGURATION
# ==========================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GENACT_BIN="$SCRIPT_DIR/genact"
SESSION="genact-hollywood"
DELAY=15
PANES=8
SPEED_MIN=1
SPEED_MAX=3
USE_BYOBU=false
EXCLUDE_MODULES=("simcity" "terraform")

# ==========================================
# CLI ARGUMENT PARSING
# ==========================================
REDRAW_ONLY=false
while [[ "$#" -gt 0 ]]; do
    case $1 in
        -d|--delay) DELAY="$2"; shift ;;
        -p|--panes) PANES="$2"; shift ;;
        -b|--byobu) USE_BYOBU=true ;;
        --min-speed) SPEED_MIN="$2"; shift ;;
        --max-speed) SPEED_MAX="$2"; shift ;;
        --redraw) REDRAW_ONLY=true ;;
        -h|--help)
            echo "Usage: $0 [options]"
            echo "  -d, --delay <sec>    Seconds between layout changes (default: 15)"
            echo "  -p, --panes <4|6|8>  Number of balanced panes (default: 8)"
            echo "  -b, --byobu          Launch using byobu-tmux instead of tmux"
            echo "  --min-speed <num>    Minimum genact speed multiplier (default: 1)"
            echo "  --max-speed <num>    Maximum genact speed multiplier (default: 3)"
            echo "  -h, --help           Show this help message"
            exit 0
            ;;
        *) echo "Unknown parameter: $1"; exit 1 ;;
    esac
    shift
done

# Validate pane count
if [[ "$PANES" != "4" && "$PANES" != "6" && "$PANES" != "8" ]]; then
    echo "Error: Pane count (-p) must be 4, 6, or 8 to maintain balanced screen geometry."
    exit 1
fi

# Verify local genact binary exists and matches CPU architecture
if [ ! -x "$GENACT_BIN" ]; then
    echo "Error: Executable 'genact' not found in $SCRIPT_DIR"
    echo "Run 'chmod +x $GENACT_BIN' if you haven't already."
    exit 1
fi

if ! "$GENACT_BIN" --version >/dev/null 2>&1; then
    echo "Error: '$GENACT_BIN' failed to execute. Check that you downloaded the correct CPU architecture (e.g., aarch64/armv7 for Raspberry Pi)."
    exit 1
fi

# Select tmux or byobu-tmux
if [ "$USE_BYOBU" = true ] && command -v byobu-tmux >/dev/null 2>&1; then
    TMUX_CMD="byobu-tmux"
else
    TMUX_CMD="tmux"
fi

# Detect tmux version to choose compatible 50% split flag (-l 50% for 3.4+, -p 50 for older)
TMUX_VER=$(tmux -V | sed -E 's/[^0-9.]//g')
TMUX_MAJOR=$(echo "$TMUX_VER" | cut -d. -f1)
TMUX_MINOR=$(echo "$TMUX_VER" | cut -d. -f2)

if [ "$TMUX_MAJOR" -gt 3 ] || { [ "$TMUX_MAJOR" -eq 3 ] && [ "$TMUX_MINOR" -ge 4 ]; }; then
    SPLIT_HALF=(-l 50%)
else
    SPLIT_HALF=(-p 50)
fi

# ==========================================
# PROCESS CLEANUP
# ==========================================
kill_genact() {
    pkill -9 -x "genact" >/dev/null 2>&1
}

cleanup() {
    [ -n "$LOOP_PID" ] && kill "$LOOP_PID" 2>/dev/null
    kill_genact
    $TMUX_CMD kill-session -t "$SESSION" >/dev/null 2>&1
    exit 0
}

# ==========================================
# MODULE FILTERING
# ==========================================
mapfile -t RAW_MODULES < <("$GENACT_BIN" -l | awk 'NR>1 {print $1}' | sed 's/,$//')

if [ ${#RAW_MODULES[@]} -eq 0 ]; then
    RAW_MODULES=(ansible bootlog bruteforce cargo cc composer cryptomining docker_build docker_image_rm download fdisk gcc go_build heartbeat kernel_compile memdump mkinitcpio rkhunter weblog)
fi

MODULES=()
for mod in "${RAW_MODULES[@]}"; do
    skip=false
    for ex in "${EXCLUDE_MODULES[@]}"; do
        if [[ "$mod" == "$ex" ]]; then
            skip=true
            break
        fi
    done
    if [ "$skip" = false ]; then
        MODULES+=("$mod")
    fi
done

# ==========================================
# CORE FUNCTIONS
# ==========================================
get_random_cmd() {
    local m1=${MODULES[$RANDOM % ${#MODULES[@]}]}
    local m2=${MODULES[$RANDOM % ${#MODULES[@]}]}
    local m3=${MODULES[$RANDOM % ${#MODULES[@]}]}
    local spd=$((RANDOM % (SPEED_MAX - SPEED_MIN + 1) + SPEED_MIN))
    echo "'$GENACT_BIN' -s $spd -m $m1 -m $m2 -m $m3"
}

randomize_grid() {
    # 1. Cleanly terminate previous genact processes and reset to pane 0
    kill_genact
    $TMUX_CMD kill-pane -a -t "$SESSION:main.0" 2>/dev/null

    # 2. Create base 2x2 grid (4 quadrants)
    $TMUX_CMD split-window -h "${SPLIT_HALF[@]}" -t "$SESSION:main.0"
    $TMUX_CMD split-window -v "${SPLIT_HALF[@]}" -t "$SESSION:main.0"
    $TMUX_CMD split-window -v "${SPLIT_HALF[@]}" -t "$SESSION:main.2"

    # 3. Determine which quadrants to split further based on PANES
    local targets=()
    if [ "$PANES" -eq 8 ]; then
        targets=(3 2 1 0)
    elif [ "$PANES" -eq 6 ]; then
        mapfile -t targets < <(shuf -i 0-3 -n 2 | sort -rn)
    fi

    # Split selected quadrants randomly horizontally or vertically
    for i in "${targets[@]}"; do
        if [ $((RANDOM % 2)) -eq 0 ]; then
            $TMUX_CMD split-window -h "${SPLIT_HALF[@]}" -t "$SESSION:main.$i"
        else
            $TMUX_CMD split-window -v "${SPLIT_HALF[@]}" -t "$SESSION:main.$i"
        fi
    done

    sleep 0.1

    # 4. Launch genact in all active panes
    local max_idx=$((PANES - 1))
    for i in $(seq 0 "$max_idx"); do
        cmd=$(get_random_cmd)
        $TMUX_CMD send-keys -t "$SESSION:main.$i" "clear && $cmd" C-m
    done
}

# Handle instant hotkey redraw
if [ "$REDRAW_ONLY" = true ]; then
    randomize_grid
    exit 0
fi

# ==========================================
# SESSION INITIALIZATION & LOOP
# ==========================================
trap cleanup INT TERM EXIT

$TMUX_CMD kill-session -t "$SESSION" 2>/dev/null
kill_genact

# Ensure valid fallback dimensions even if tput returns 0 over SSH/headless
COLS=$(tput cols 2>/dev/null)
LINES=$(tput lines 2>/dev/null)
[[ -z "$COLS" || "$COLS" -lt 20 ]] && COLS=200
[[ -z "$LINES" || "$LINES" -lt 10 ]] && LINES=50

$TMUX_CMD new-session -d -s "$SESSION" -n "main" -x "$COLS" -y "$LINES"
# Prevent tmux 3.5a from destroying the detached session before attach-session runs
$TMUX_CMD set-option -t "$SESSION" destroy-unattached off
$TMUX_CMD set-option -t "$SESSION" status off
$TMUX_CMD set-option -t "$SESSION" mouse off

SELF_PATH="$SCRIPT_DIR/$(basename "${BASH_SOURCE[0]}")"
$TMUX_CMD bind-key -n r run-shell -b "'$SELF_PATH' -p $PANES --min-speed $SPEED_MIN --max-speed $SPEED_MAX --redraw"
$TMUX_CMD bind-key -n q kill-session -t "$SESSION"

# Build initial layout
randomize_grid

# Background timer loop
(
    while $TMUX_CMD has-session -t "$SESSION" 2>/dev/null; do
        sleep "$DELAY"
        if $TMUX_CMD has-session -t "$SESSION" 2>/dev/null; then
            randomize_grid
        fi
    done
) &
LOOP_PID=$!

# Attach to session
$TMUX_CMD attach-session -t "$SESSION"
