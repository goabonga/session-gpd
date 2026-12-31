#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of the tmux session: the packaged configuration loads in a private
# tmux server, the user file is read, and tmux-session attaches or creates.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
conf=$datadir/tmux.conf
tools tmux date

# Loading reports nothing: no unknown option, no failing command.
tmux_start
check_eq "the configuration loads without a message" "" "$(t source-file "$conf" 2>&1)"
check_eq "the prefix is C-a" C-a "$(t show -gv prefix)"
check "C-a r reloads the installed file" \
  sh -c "tmux -S '$SOCK' list-keys -T prefix r | grep -qF 'source-file $conf'"
check_eq "the example user file loads without a message" "" \
  "$(t source-file "$datadir/examples/tmux.conf" 2>&1)"
check "the example binds Alt+e" sh -c "tmux -S '$SOCK' list-keys -T root M-e | grep -q send-keys"
tmux_stop

# Started the way tmux-session starts it, with a user file.
mkdir -p "$HOME/.config/session-gpd"
echo 'set -g @user-file yes' >"$HOME/.config/session-gpd/tmux.conf"
tmux_start "$conf"
check_eq "the configuration given with -f is applied" vi "$(t show -gwv mode-keys)"
check_eq "the user file is read" yes "$(t show -gv @user-file)"
tmux_stop

# tmux-session, with a stub tmux.
LOG=$T/log
export LOG
rm "$T/tools/tmux"
stub tmux 'echo "tmux $*" >>"$LOG"
for f in /proc/$$/fd/*; do echo "fd ${f##*/}" >>"$LOG"; done
if [ "$1" = has-session ]; then exit "${HAS_SESSION:-1}"; fi'
"$libdir/tmux-session" 9>"$T/inherited"
check "without a session, main is created with the packaged file" \
  has "$LOG" "tmux -f $conf new-session -s main"
check_not "the inherited descriptors are closed" grep -qx "fd 9" "$LOG"
rm "$LOG"
HAS_SESSION=0 "$libdir/tmux-session"
check "with a session, it is attached" has "$LOG" "tmux attach-session"
check_not "and none is created" has "$LOG" "new-session"

# The launcher runs tmux-session in foot when tmux is installed.
stub tty 'echo /dev/tty1'
stub cage 'shift 2; exec "$@"'
stub foot 'echo "foot $*" >>"$LOG"'
rm "$LOG"
"$bindir/session-gpd"
check "foot runs tmux-session" has "$LOG" "foot --config=$datadir/foot.ini $libdir/tmux-session"
rm "$T/stubs/tmux" "$LOG"
"$bindir/session-gpd"
check "without tmux, foot runs the shell" grep -qx "foot --config=$datadir/foot.ini" "$LOG"

finish
