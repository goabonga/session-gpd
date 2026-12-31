#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Prints the left part of tmux's status-right: an SSH segment (server IP)
# when the tmux client runs inside an SSH session, then the opening arrow
# of the next segment. Usage: ssh-ip.sh <client_pid> [next_background [previous_background]]
next=${2:-#073642}
prev=${3:-#002b36}
ip=$(tr '\0' '\n' < "/proc/$1/environ" 2>/dev/null | sed -n 's/^SSH_CONNECTION=//p' | awk '{print $3}')
if [ -n "$ip" ]; then
  printf '#[fg=#fc9900,bg=%s]#[fg=#002b36,bg=#fc9900,nobold] \uf0ac %s #[fg=%s,bg=#fc9900,nobold]' "$prev" "$ip" "$next"
else
  printf '#[fg=%s,bg=%s]' "$next" "$prev"
fi
