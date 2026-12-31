#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Helper for the ":" prompt. "save" records the message log state; "done" runs
# after the typed command (@prompt is 2 meanwhile, marker orange): if the command
# produced a message (e.g. "unknown command") the marker turns red (@prompt 3) and
# the window tabs stay hidden until that message is gone, otherwise everything
# comes back at once. Only real message entries are counted (the log also records
# our own set-option commands, whose text would otherwise match).
state() {
  msgs=$(tmux show-messages | grep -E '^[0-9]+:[0-9]+: [^ ]+ message: ')
  printf '%s|%s' "$(printf '%s\n' "$msgs" | grep -c .)" "$(printf '%s\n' "$msgs" | tail -n1 | cksum)"
}
refresh() {
  for c in $(tmux list-clients -F '#{client_name}'); do tmux refresh-client -S -t "$c"; done
}
case $1 in
  save) tmux set -g @msgstate "$(state)" ;;
  done)
    if [ "$(state)" != "$(tmux show -gqv @msgstate)" ]; then
      tmux set -g @prompt 3
      refresh
      # done starts 0.15s after the message, so wait that much less
      sleep "$(awk -v t="$(tmux show -gv display-time)" 'BEGIN { print t / 1000 - 0.15 }')"
    fi
    tmux set -gu @prompt
    refresh
    ;;
esac
exit 0
