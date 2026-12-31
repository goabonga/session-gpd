#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Drives the form of Remote SSH in a window of a private tmux server: the keys
# are sent to its pane and the result is read from the screen, from the flash
# of the status line and from the ssh configuration.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
tools tmux date awk tail sleep
tmux_start
opt() { t show -gqv "$1"; }
# open: a fresh form; keys <key>...: typed in it; screen: what it shows.
open() {
  t kill-window -t form 2>/dev/null
  t set -gu @flash
  t new-window -d -n form "$libdir/form.sh client0 remote-ssh-connect Address= User= +Permanent=0"
  sleep 0.5
}
keys() {
  t send-keys -t form "$@"
  sleep 0.3
}
screen() { t capture-pane -p -t form; }
# flashed <text>: the status line flashes the text within five seconds.
flashed() {
  i=0
  while [ $i -lt 50 ]; do
    case $(opt @flash) in *"$1"*) return 0 ;; esac
    sleep 0.1
    i=$((i + 1))
  done
  return 1
}

open
out=$(screen)
check "the form shows its fields" says_re "Address"
check "its checkbox, unchecked" says_re "Permanent +\[ \]"
check "and its buttons" says_re "\[ Cancel \] +\[ Confirm \]"
keys -l 'bad!addr'
out=$(screen)
check "typing fills the focused field" says_re "Address +bad!addr"
keys Enter
keys -l bobx
keys BSpace
out=$(screen)
check "Enter moves to the next field, Backspace erases" says_re "User +bob *$"
keys Enter Space
out=$(screen)
check "Space checks the checkbox" says_re "Permanent +\[x\]"
keys Space Tab Right Enter
check "Confirm gives the values to the action" flashed "Remote SSH: invalid address bad!addr"

open
keys -l 192.0.2.7
keys Escape
check "Escape cancels" flashed Cancelled
check_not "and runs no action" test -e "$HOME/.ssh/config"

open
keys Tab Tab Tab Enter
check "the Cancel button cancels" flashed Cancelled

open
keys -l 192.0.2.7
keys Down
keys -l bob
keys Down Space Down Right Enter
i=0
while [ ! -s "$HOME/.ssh/config" ] && [ $i -lt 50 ]; do
  sleep 0.1
  i=$((i + 1))
done
check "a confirmed permanent host reaches the ssh configuration" has "$HOME/.ssh/config" "Host 192.0.2.7"
check "with its user" has "$HOME/.ssh/config" "    User bob"

finish
