#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Prints the volume segment of tmux's status-right (between the time and the
# battery), coloured like the date segment, grey text when muted: the arrow
# from the time segment, an icon following the level and the level. ALSA: the
# GPD's DAC1 control (the one the hotkeys change), through mixer (mixer-gpd),
# else amixer; on another card, Master through amixer. Nothing without a mixer. ASOUND_CARDS is /proc/asound/cards, for tests.
# Usage: volume.sh [previous_background]
prev=${1:-#b58900}
if grep -q chtrt5645 "${ASOUND_CARDS:-/proc/asound/cards}" 2>/dev/null; then
  pocket=1
  card='-c chtrt5645'
  control=DAC1
else
  pocket=
  card=
  control=Master
fi
level=
if [ -n "$pocket" ] && command -v mixer >/dev/null 2>&1; then
  # "<percent|-> <on|off|->"; the card is read the way amixer -c does, with its mute switch.
  out=$(mixer --card sysdefault:chtrt5645 --get "$control" 2>/dev/null)
  level=${out%% *}
  case $level in ''|*[!0-9]*) level= ;; esac
  muted=0
  [ "${out#* }" = off ] && muted=1
fi
if [ -z "$level" ]; then
  # shellcheck disable=SC2086
  out=$(amixer $card sget "$control" 2>/dev/null)
  level=$(printf '%s\n' "$out" | sed -n 's/.*Playback.*\[\([0-9]*\)%\].*/\1/p' | sort -n | tail -1)
  [ -n "$level" ] || exit 0
  # Muted when every channel switch is off.
  muted=0
  if printf '%s\n' "$out" | grep -q '\[off\]' && ! printf '%s\n' "$out" | grep -q '\[on\]'; then muted=1; fi
fi
fg='#93a1a1'
if [ "$muted" = 1 ]; then
  fg='#586e75'
  icon=$(printf '\363\260\235\237')   # 󰝟
elif [ "$level" -le 25 ]; then
  icon=$(printf '\363\260\225\277')   # 󰕿
elif [ "$level" -le 65 ]; then
  icon=$(printf '\363\260\226\200')   # 󰖀
else
  icon=$(printf '\363\260\225\276')   # 󰕾
fi
printf '#[fg=#073642,bg=%s]\356\202\262#[fg=%s,bg=#073642,nobold] %s %s%% ' "$prev" "$fg" "$icon" "$level"
