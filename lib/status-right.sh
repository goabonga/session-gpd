#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Prints the part of tmux's status-right between the flash and the host: the
# SSH segment (ssh-ip.sh), then date, time and volume (volume.sh), except in a
# compact client, whose own bar already shows them:
# Alacritty, or the TigerVNC-X client shell (TIGERVNC_X_CLIENT_SHELL=1 in the
# client's environment; older viewers use the session vnc-rfb-local).
# Usage: status-right.sh <client_pid> <client_termname> <session_name> <flash: 0|1>
dir='@LIBDIR@'
[ "$4" = 1 ] && prev='#268bd2' || prev='#002b36'
if [ "$2" = alacritty ] || [ "$3" = vnc-rfb-local ] ||
   tr '\0' '\n' < "/proc/$1/environ" 2>/dev/null | grep -qx 'TIGERVNC_X_CLIENT_SHELL=1'; then
  "$dir/ssh-ip.sh" "$1" '#859900' "$prev"
else
  "$dir/ssh-ip.sh" "$1" '#073642' "$prev"
  printf '#[fg=#93a1a1 bg=#073642] \357\201\263 %s #[fg=#b58900 bg=#073642]\356\202\262#[fg=#002b36 bg=#b58900 nobold] \357\200\227 %s ' \
    "$(date '+%d %b')" "$(date +%H:%M)"
  # Volume (if any) after the time.
  vol=$("$dir/volume.sh")
  printf %s "$vol"
  if [ -n "$vol" ]; then prev='#073642'; else prev='#b58900'; fi
  # Arrow to the host.
  printf '#[fg=#859900,bg=%s]\356\202\262' "$prev"
fi
