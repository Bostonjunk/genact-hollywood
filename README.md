# Genact Hollywood Grid

A lightweight Bash wrapper for `tmux` and `byobu` that turns [`genact`](https://github.com/svenstaro/genact) into a multi-pane, Hollywood-style hacker dashboard. Designed for Raspberry Pi setups using a standalone `genact` binary, it periodically re-randomizes screen splits, active modules, and simulation speeds while preventing panes from shrinking into unreadable slivers.

## Features
* **Balanced Screen Geometry:** Splits the terminal into a 2x2 grid before subdividing quadrants, guaranteeing every pane gets 1/4th, 1/6th, or 1/8th of the display.
* **Auto-Rotating Layout & Modules:** Automatically rebuilds the grid and cycles `genact` modules on a configurable timer.
* **Zero-Prefix Hotkeys:** Press `r` to re-roll the screen instantly or `q` to quit cleanly without needing `tmux`/`byobu` prefix keys.
* **Standalone Binary Support:** Runs directly from a local `genact` executable in the same directory (ideal for Raspberry Pi OS / ARM architectures).

## Prerequisites
* `tmux` (or `byobu`) installed (`sudo apt install tmux`)
* A compiled `genact` binary placed in the **same directory** as `genact-hollywood.sh`

## Setup
Make both the `genact` binary and the launcher script executable:

```bash
chmod +x genact genact-hollywood.sh
```

## Usage
Run with default settings (8 panes, 15-second rotation, `tmux`):
```bash
./genact-hollywood.sh
```

### Command-Line Options

| Flag | Description | Default |
| :--- | :--- | :--- |
| `-d`, `--delay <sec>` | Seconds between automatic layout and module changes | `15` |
| `-p`, `--panes <4\|6\|8>` | Number of balanced panes (`6` works well for 7" Pi screens) | `8` |
| `-b`, `--byobu` | Launch via `byobu-tmux` instead of standard `tmux` | `false` |
| `--min-speed <num>` | Minimum `genact` speed multiplier | `1` |
| `--max-speed <num>` | Maximum `genact` speed multiplier | `3` |
| `-h`, `--help` | Display help message | — |

### Examples
* **For a 7-inch Raspberry Pi touchscreen (6 panes, lower CPU load):**
  ```bash
  ./genact-hollywood.sh -p 6 --max-speed 2
  ```
* **Fast rotation using Byobu:**
  ```bash
  ./genact-hollywood.sh -d 8 -b
  ```

## Controls (While Running)
* **`r`** — Immediately re-randomize the pane layout and modules.
* **`q`** — Quit immediately, stop the background timer, and clean up the session.

## Customization
To change which `genact` modules are excluded from rotation, edit the `EXCLUDE_MODULES` array at the top of `genact-hollywood.sh`:
```bash
EXCLUDE_MODULES=("simcity" "terraform")
```
