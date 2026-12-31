#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of the menus with a stub tmux recording the menu it is asked to show:
# one line per argument, so an item is three lines (label, key, command).
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
LOG=$T/log
export LOG
stub tmux 'for a in "$@"; do printf "%s\n" "$a"; done >>"$LOG"
echo -- >>"$LOG"'
# m <menu|action> [arg...]: runs menu.sh for the client client0, with a fresh
# record.
m() {
  rm -f "$LOG"
  "$libdir/menu.sh" client0 "$@" >/dev/null 2>&1
}
# item <label>: the label, the key and the command of a menu item.
item() { grep -F -A2 -- "$1" "$LOG"; }
# disabled <label>: the item is shown but cannot be chosen.
disabled() { grep -q -- "^-.*$1" "$LOG"; }

# Session menu.
m session
check "the menu is shown" grep -qx display-menu "$LOG"
check "on the client that asked" grep -qx client0 "$LOG"
check "above the status line" grep -qx S "$LOG"
out=$(item Logout)
check "Logout detaches the client" says detach-client
out=$(item "Shut down")
check "Shut down asks first" says "confirm-before"
check "then powers off in place of the client" says 'detach-client -E "systemctl poweroff'

finish
