#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of the key help in a private tmux server: the help key table and the
# description shown for bound and unbound keys.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
tools tmux date awk cut sleep
mkdir -p "$HOME/.config/session-gpd"
echo 'bind X display-message hello' >"$HOME/.config/session-gpd/tmux.conf"
tmux_start "$datadir/tmux.conf"
opt() { t show -gqv "$1"; }
# describe <key>: what key-help.sh flashes for the key.
describe() {
  t set -gu @flash
  t set -g @qkey "$1"
  t run-shell -b "$libdir/key-help.sh"
  i=0
  while [ -z "$(opt @flash)" ] && [ $i -lt 50 ]; do
    sleep 0.1
    i=$((i + 1))
  done
  opt @flash
}

out=$(t list-keys -T prefix /)
check "C-a / waits for a key" says "switch-client -T help"
out=$(t list-keys -T help)
check "the keys of the prefix table are in the help table" says_re "help +c +set-option -g @qkey c"
check "those of the user file too" says_re "help +X +set-option -g @qkey X"
check "Escape leaves the help" says_re "help +Escape +set-option -gu @flash"

check_eq "a key with a note shows it" "c: Create a new window" "$(describe c)"
check_eq "a key of the configuration shows its note" "/: Describe a key" "$(describe /)"
check_eq "a key without a note shows its command" "X: display-message hello" "$(describe X)"
check_eq "the semicolon is described" ";: Move to the previously active pane" "$(describe '\;')"
check_eq "an unbound key is unknown" "F12: Unknown key" "$(describe F12)"

finish
