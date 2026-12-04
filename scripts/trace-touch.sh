#!/usr/bin/env bash
# Live driver trace for comparison with touch.window_input and touch.canvas_input.
# Usage: bash scripts/trace-touch.sh [adb-serial] [touchscreen-event-node]
set -euo pipefail

adb_cmd=(adb)
if [[ -n ${1:-} ]]; then adb_cmd+=(-s "$1"); fi
listing=$("${adb_cmd[@]}" shell getevent -lp)
screens=$(awk '
  function screen() { if (!pointer && (direct || multitouch) && x && y) print node }
  /^add device [0-9]+:/ { screen(); node=$NF; sub(/\r$/, "", node); direct=pointer=multitouch=x=y=0 }
  /INPUT_PROP_DIRECT/ { direct=1 }
  /INPUT_PROP_POINTER/ { pointer=1 }
  /ABS_MT_TRACKING_ID/ { multitouch=1 }
  /[[:space:]]ABS_(MT_POSITION_)?X[[:space:]]/ { x=1 }
  /[[:space:]]ABS_(MT_POSITION_)?Y[[:space:]]/ { y=1 }
  END { screen() }
' <<< "$listing")

node=${2:-$screens}
if [[ ! $node =~ ^/dev/input/event[0-9]+$ ]] || ! grep -Fxq -- "$node" <<< "$screens"; then
  echo "Select one readable touchscreen as the second argument. Detected: ${screens:-none}" >&2
  exit 1
fi

# getevent reports device uptime. Output only event types, never positions,
# tracking IDs or key values. A position update can also be the first contact.
echo "Tracing $node. Press Ctrl-C to stop." >&2
"${adb_cmd[@]}" shell getevent -lt "$node" | awk '
  /^\[/ {
    sub(/^\[ */, "")
    stamp=$1
    sub(/\]$/, "", stamp)
    if ($2 == "EV_ABS" && $3 == "ABS_MT_TRACKING_ID") {
      if ($4 ~ /^ffffffff/) ended=1; else began=1
    }
    if ($2 == "EV_KEY" && $3 == "BTN_TOUCH") {
      if ($4 ~ /^DOWN/) began=1
      if ($4 ~ /^UP/) ended=1
    }
    if ($2 == "EV_ABS" && $3 ~ /^(ABS_(MT_POSITION_)?[XY])$/) position=1
    if ($2 == "EV_SYN" && $3 == "SYN_DROPPED") {
      print stamp, "dropped"; fflush()
      began=position=ended=0
    }
    if ($2 == "EV_SYN" && $3 == "SYN_REPORT") {
      if (began || position || ended) {
        print stamp, "begin=" began+0, "position_update=" position+0, "end=" ended+0
        fflush()
      }
      began=position=ended=0
    }
  }
'
