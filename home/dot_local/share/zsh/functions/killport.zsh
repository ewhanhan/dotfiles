#
# killport - kill process listening on a port
#
# Usage: killport <port>
#
# Finds and kills the process listening on the specified TCP port.
# Use tab completion to see available ports with fzf-tab preview.
#
# Examples:
#   killport 3000     # Kill process on port 3000
#   killport 8080     # Kill process on port 8080
#

function killport {
  emulate -L zsh

  if (($# != 1)); then
    echo 'Usage: killport <port>' >&2
    return 1
  fi

  local port=$1
  local pid
  pid=$(lsof -t -i :"${port}" 2>/dev/null | head -1)

  if [[ -z "${pid}" ]]; then
    echo "No process listening on port ${port}" >&2
    return 1
  fi

  local comm
  comm=$(ps -p "${pid}" -o comm= 2>/dev/null | xargs)
  kill "${pid}" && echo "Killed ${comm##*/} (PID ${pid}) on port ${port}"
}
