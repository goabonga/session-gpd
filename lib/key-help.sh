#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Shows what a prefix key does in the status-right flash (@flash), then
# clears it after a few seconds. The key comes from the @qkey option.
key=$(tmux show -gqv @qkey)
[ "$key" = '\;' ] && key=';'
msg=$(tmux list-keys -N -P '' -T prefix |
  KEY=$key awk '$1 == ENVIRON["KEY"] { sub(/^ *[^ ]+ +/, ""); print; exit }')
[ -n "$msg" ] || msg=$(tmux list-keys -T prefix -- "$key" 2>/dev/null |
  sed 's/^bind-key  *\(-r  *\)\{0,1\}-T  *prefix  *[^ ]*  *//')
[ -n "$msg" ] || msg="Unknown key"
text=$(printf '%s: %s' "$key" "$msg" | cut -c1-60 | sed 's/#/##/g')
tmux set -g @flash "$text"
tmux refresh-client -S
sleep 5
[ "$(tmux show -gqv @flash 2>/dev/null)" = "$text" ] && tmux set -gu @flash \; refresh-client -S
exit 0
