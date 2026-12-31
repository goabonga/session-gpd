#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Prints the battery segment of tmux's status-right (between the time and the
# host): a Nerd Font icon following the charge level (a battery with a bolt
# while the charger is plugged in) and the level, coloured like the date
# segment. Below 20% on battery, a blinking alert icon instead. Arrows from the
# previous segment (time, yellow; thin separator after the volume, same
# background) and to the host (green). Without a battery, only the arrow from
# the previous segment to the host is printed. POWER_SUPPLY is
# /sys/class/power_supply, for tests.
# Usage: battery.sh [previous_background]
prev=${1:-#b58900}
host_bg='#859900'
supply=${POWER_SUPPLY:-/sys/class/power_supply}
for d in "$supply"/*; do
  [ "$(cat "$d/type" 2>/dev/null)" = Battery ] || continue
  cap=$(cat "$d/capacity" 2>/dev/null) || continue
  status=$(cat "$d/status" 2>/dev/null)
  break
done
if [ -z "$cap" ]; then
  printf '#[fg=%s,bg=%s]' "$host_bg" "$prev"
  exit
fi
# The battery can report "Discharging" while plugged in (full, maintenance
# mode), so a power supply that is online also counts as charging.
charging=0
case $status in Charging|Full) charging=1 ;; esac
for d in "$supply"/*; do
  [ "$(cat "$d/type" 2>/dev/null)" = Battery ] && continue
  [ "$(cat "$d/online" 2>/dev/null)" = 1 ] && charging=1
done
# Icons by tens: 󰁺 10% ... 󰂂 90%, 󰁹 full; 󰂄 while charging.
icons=($'\U000f007a' $'\U000f007b' $'\U000f007c' $'\U000f007d' $'\U000f007e' \
       $'\U000f007f' $'\U000f0080' $'\U000f0081' $'\U000f0082' $'\U000f0079')
i=$(( (cap + 5) / 10 - 1 )); (( i < 0 )) && i=0; (( i > 9 )) && i=9
bg='#073642'
fg='#93a1a1'
attr=''
if (( charging )); then
  icon=$'\U000f0084'
elif (( cap < 20 )); then
  icon=$'\U000f0083'  # 󰂃, blinking
  attr=',blink'
else
  icon=${icons[i]}
fi
if [ "$prev" = "$bg" ]; then
  printf '#[fg=#586e75,bg=%s]\ue0b3' "$bg"
else
  printf '#[fg=%s,bg=%s]\ue0b2' "$bg" "$prev"
fi
printf '#[fg=%s,bg=%s,nobold%s] %s %s%% #[fg=%s,bg=%s,noblink]\ue0b2' \
  "$fg" "$bg" "$attr" "$icon" "$cap" "$host_bg" "$bg"
