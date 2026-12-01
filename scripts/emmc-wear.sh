#!/bin/sh
# emmc-wear.sh: how worn an Ola head unit's storage is, and how fast it is
# being written now. Read-only: it only reads files through `adb shell`,
# changes nothing and needs no root. It prints no serial number, VIN or
# address, so its output can be shared as it is.
#
#   scripts/emmc-wear.sh                 # the one device adb sees
#   scripts/emmc-wear.sh 10.1.1.105:5555 # a given device (adb devices)
#   WINDOW=300 scripts/emmc-wear.sh      # measure for 5 min (default 2)
#
# The scooter has to stay awake while it measures: the head unit's clock
# stops while it sleeps, so a sleeping minute does not count.

set -eu

WINDOW="${WINDOW:-120}"
if [ $# -ge 1 ]; then ADB="adb -s $1"; else ADB="adb"; fi

sh_() { $ADB shell "$1" 2>/dev/null | tr -d '\r'; }

if ! err=$($ADB get-state 2>&1 >/dev/null); then
  case "$err" in
    *"more than one"*) echo "adb sees more than one device: name the scooter, e.g. $0 <scooter-ip>:5555 (see adb devices)." >&2 ;;
    *) echo "No device on adb. Connect first (adb connect <scooter-ip>:5555)." >&2 ;;
  esac
  exit 1
fi

card=$(sh_ 'ls -d /sys/class/mmc_host/mmc0/mmc0:* 2>/dev/null | head -1')
read_card() { [ -n "$card" ] && sh_ "cat $card/$1" || true; }

life_text() {
  case "$1" in
    0x00|"") echo "not given" ;;
    0x0b) echo "PAST ITS RATED LIFE" ;;
    0x0*|0x0a)
      n=$(printf '%d' "$1"); echo "$(( (n - 1) * 10 ))-$(( n * 10 )) % of rated life used" ;;
    *) echo "unknown ($1)" ;;
  esac
}
eol_text() {
  case "$1" in
    01|0x01) echo "normal" ;;
    02|0x02) echo "WARNING: 80 % of spare blocks used" ;;
    03|0x03) echo "URGENT: spare blocks nearly gone" ;;
    *) echo "not given" ;;
  esac
}

userdata_stat() {
  sh_ 'for p in /sys/block/mmcblk0/mmcblk0p*; do grep -q PARTNAME=userdata $p/uevent 2>/dev/null && cat $p/stat && break; done'
}
uptime_s() { sh_ 'cut -d" " -f1 /proc/uptime'; }

name=$(read_card name); made=$(read_card date)
set -- $(read_card life_time) ""
life_a=$1; life_b=${2:-}
eol=$(read_card pre_eol_info)
size=$(sh_ 'cat /sys/block/mmcblk0/size')
kernel=$(sh_ 'uname -r')
android=$(sh_ 'getprop ro.build.version.release')
datadev=$(sh_ "grep ' /data ' /proc/mounts | head -1 | cut -d' ' -f1")
datadev=${datadev##*/}
lifetime_kb=$( [ -n "$datadev" ] && sh_ "cat /sys/fs/ext4/$datadev/lifetime_write_kbytes" || true)

echo "Head unit storage (eMMC)"
echo "  chip:            ${name:-?}${made:+, made $made}${size:+, $(awk -v s="$size" 'BEGIN{printf "%.0f", s*512/1e9}') GB}"
echo "  wear (type A):   $(life_text "$life_a")"
[ -n "$life_b" ] && echo "  wear (type B):   $(life_text "$life_b")"
echo "  spare blocks:    $(eol_text "$eol")"
[ -n "$lifetime_kb" ] && echo "  written to /data since it was made: $(( lifetime_kb / 1000000000 )).$(( lifetime_kb / 100000000 % 10 )) TB"
echo "  Android $android, kernel $kernel"

s1=$(userdata_stat); u1=$(uptime_s)
if [ -z "$s1" ]; then
  echo "  (the data partition's counters cannot be read here)"
  exit 0
fi
set -- $s1; w1=$7
up_h=$(awk -v u="$u1" 'BEGIN{printf "%.1f", u/3600}')
echo "  written since the head unit started: $(( w1 / 2097152 )) GB in $up_h h"

echo
echo "Measuring for ${WINDOW} s; keep the scooter awake..."
sleep "$WINDOW"
s2=$(userdata_stat); u2=$(uptime_s)
set -- $s2; w2=$7
awk -v a="$w1" -v b="$w2" -v ua="$u1" -v ub="$u2" 'BEGIN{
  d=ub-ua; mb=(b-a)*512/1e6
  if (d < 30) { print "  The head unit slept through the window: run again with it awake."; exit }
  printf "  now: %.0f MB in %.0f s awake = %.0f MB an hour, %.1f GB a day\n", mb, d, mb/d*3600, mb/d*86400/1000
}'

case "$kernel" in
  3.*|4.[0-9].*|4.1[0-7].*)
    echo
    echo "Note: on this kernel, deleting files (discard) also counts as writing, so these"
    echo "figures are an upper bound. The chip's own wear estimate above is not affected." ;;
esac
