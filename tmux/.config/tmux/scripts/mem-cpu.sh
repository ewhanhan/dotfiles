#!/usr/bin/env bash
# Memory + CPU statusline for tmux
# macOS: uses memory_pressure (Activity Monitor metric) + tmux-mem-cpu-load (CPU)
# Other: uses tmux-mem-cpu-load for both

TMUX_MEM_CPU_LOAD="${TMUX_PLUGIN_MANAGER_PATH}tmux-mem-cpu-load/tmux-mem-cpu-load"
set -- --interval 2 -a 0 -m 2 -g 0

# Bail early if binary missing
[[ -x "$TMUX_MEM_CPU_LOAD" ]] || exit 1

# Fallback: original tmux-mem-cpu-load behavior
fallback() {
  "$TMUX_MEM_CPU_LOAD" "$@" | sed 's/\.[0-9]*%/%/g; s/^/󰍛 /; s/  / 󰓅 /'
}

# macOS: memory_pressure for memory, tmux-mem-cpu-load for CPU
case "$(uname)" in
  Darwin)
    mem=$(memory_pressure 2>/dev/null | awk '/free percentage/{print 100-$NF}')

    # Validate: must be integer 0-100
    case "$mem" in
      [0-9] | [1-9][0-9] | 100) ;;
      *)
        fallback "$@"
        exit
        ;;
    esac

    cpu=$("$TMUX_MEM_CPU_LOAD" "$@" | awk '{gsub(/\.[0-9]+%/,"%"); print $2}')
    printf '󰍛 %s%% 󰓅 %s' "$mem" "$cpu"
    ;;
  *)
    fallback "$@"
    ;;
esac
