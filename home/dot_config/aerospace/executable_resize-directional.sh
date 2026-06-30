#!/bin/bash
#
# resize-directional - layout- and edge-aware window resize for AeroSpace
#
# Usage: resize-directional.sh h|j|k|l
#
# AeroSpace's `resize` is window-relative and exposes no window geometry, so it
# can't tell which screen edge the focused window sits against; the divider
# moves in the pressed direction regardless of where the window is. This script
# supplies the missing direction:
#
#   - h/l always resize WIDTH, j/k always resize HEIGHT (axis fixed by the key).
#   - When the focused window is in a tiled container of the matching
#     orientation (h_tiles for h/l, v_tiles for j/k), the resize direction is
#     ambiguous, so the classifier reads the window's rect and reports which
#     edge it hugs; the sign is chosen so the window grows toward screen center
#     and shrinks from the edge.
#   - In any other layout the axis stays fixed and a default sign is used
#     (this may no-op if there is no divider on that axis).
#
# The classifier reads geometry via CGWindowList (no Accessibility permission,
# unlike AX/System Events) plus NSScreen (dock-aware usable frame), and works
# from geometry rather than a focus-probe so the cursor doesn't flicker through
# `on-focus-changed`. It targets the focused window by AEROSPACE_WINDOW_ID (set
# by AeroSpace for exec-* commands), falling back to the frontmost normal-layer
# window when that id isn't found.
#
# Tunables: edge tolerance (t=40) inside _classify, and _STEP below.
#
# https://github.com/nikitabobko/AeroSpace/discussions/1007

set -o nounset
set -o errexit
set -o pipefail

_ME="$(basename "${0}")"
readonly _ME

# Pixels added/removed per keypress.
readonly _STEP=50

### Geometry classifier ######################################################

# _classify()
#
# Print "<horiz> <vert>" describing which screen edges the focused window hugs,
# where <horiz> is one of left|right|mid and <vert> is one of top|bottom|mid.
# Prints "mid mid" if the window can't be located. The Y math intentionally
# flips CGWindowList's top-left origin into NSScreen's bottom-left.
_classify() {
  osascript -l JavaScript - "${AEROSPACE_WINDOW_ID:-0}" <<'JXA'
function run(argv) {
  ObjC.import("CoreGraphics");
  ObjC.import("AppKit");
  var wid = parseInt(argv[0], 10) || 0;
  var scr = $.NSScreen.screens.js;
  var wins = ObjC.deepUnwrap(ObjC.castRefToObject(
      $.CGWindowListCopyWindowInfo($.kCGWindowListOptionOnScreenOnly, 0)));
  var win = (wid && wins.find(function(w) {
          return w.kCGWindowNumber === wid;
      })) ||
      wins.find(function(w) {
          return w.kCGWindowLayer === 0;
      });
  if (!win) {
      return "mid mid";
  }
  var b = win.kCGWindowBounds;
  var prim = scr.find(function(s) {
      return s.frame.origin.x === 0 && s.frame.origin.y === 0;
  }) || scr[0];
  var x = b.X,
      ww = b.Width;
  var minY = prim.frame.size.height - b.Y - b.Height,
      maxY = minY + b.Height;
  var cx = x + ww / 2,
      cy = minY + b.Height / 2;
  var sc = scr.find(function(s) {
      var v = s.visibleFrame;
      return cx >= v.origin.x && cx < v.origin.x + v.size.width &&
          cy >= v.origin.y && cy < v.origin.y + v.size.height;
  }) || $.NSScreen.mainScreen;
  var v = sc.visibleFrame,
      t = 40;
  var L = (x - v.origin.x) <= t,
      R = (v.origin.x + v.size.width - (x + ww)) <= t;
  var B = (minY - v.origin.y) <= t,
      T = (v.origin.y + v.size.height - maxY) <= t;
  return (L && !R ? "left" : (R && !L ? "right" : "mid")) +
      " " + (T && !B ? "top" : (B && !T ? "bottom" : "mid"));
}
JXA
}

# _hugs <horiz|vert> <value>
#
# Return 0 if the focused window hugs the requested screen edge. <horiz>
# inspects the first classifier field, <vert> the second.
_hugs() {
  local _out
  _out="$(_classify || true)"
  case "${1}" in
    horiz) [[ "${_out%% *}" == "${2}" ]] ;;
    vert) [[ "${_out##* }" == "${2}" ]] ;;
    *) return 1 ;;
  esac
}

### Resize ###################################################################

# _resize <width|height> <+|->
_resize() {
  aerospace resize "${1}" "${2}${_STEP}"
}

### Main #####################################################################

_main() {
  local _dir="${1:-}"
  local _par

  _par="$(aerospace list-windows --focused \
    --format '%{window-parent-container-layout}' 2>/dev/null || true)"

  case "${_dir}" in
    # Width keys. Grow toward center / shrink from the right edge in h_tiles;
    # fixed default sign otherwise.
    h)
      if [[ "${_par}" == "h_tiles" ]] && _hugs horiz right; then
        _resize width +
      else
        _resize width -
      fi
      ;;
    l)
      if [[ "${_par}" == "h_tiles" ]] && _hugs horiz right; then
        _resize width -
      else
        _resize width +
      fi
      ;;
    # Height keys. j and k share the v_tiles edge test, opposite signs.
    j)
      if [[ "${_par}" == "v_tiles" ]] && ! _hugs vert top; then
        _resize height -
      else
        _resize height +
      fi
      ;;
    k)
      if [[ "${_par}" == "v_tiles" ]] && ! _hugs vert top; then
        _resize height +
      else
        _resize height -
      fi
      ;;
    *)
      printf 'usage: %s h|j|k|l\n' "${_ME}" >&2
      return 2
      ;;
  esac
}

_main "$@"
