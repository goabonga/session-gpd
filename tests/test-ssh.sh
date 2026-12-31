#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of tmux-ssh with stub ssh and tmux programs: plain ssh outside tmux,
# the command that replaces the client inside tmux.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
LOG=$T/log
export LOG
stub ssh 'echo "ssh $*" >>"$LOG"'
# One line per argument: the command given to detach-client spans lines.
stub tmux 'if [ "$1" = display-message ]; then echo work; exit; fi
for a in "$@"; do printf "arg %s\n" "$a" >>"$LOG"; done'

"$bindir/tmux-ssh" >/dev/null 2>&1
check_eq "no argument exits with 2" 2 $?
check_not "and runs nothing" test -e "$LOG"

"$bindir/tmux-ssh" -p 2222 host.example uptime
check "outside tmux it is ssh" has "$LOG" "ssh -p 2222 host.example uptime"
check_not "outside tmux the client is not detached" has "$LOG" "detach-client"

rm "$LOG"
TMUX=$T/none,1,0 SSH_AUTH_SOCK=/run/agent "$bindir/tmux-ssh" -p 2222 host.example "it's"
check "inside tmux the client is detached" grep -qx "arg detach-client" "$LOG"
check "ssh gets its arguments quoted" has "$LOG" "ssh '-p' '2222' 'host.example' 'it'\\''s'"
check "ssh gets the agent socket" has "$LOG" "SSH_AUTH_SOCK='/run/agent'"
check "ssh gets a common terminal type" has "$LOG" "TERM='xterm-256color'"
check "the session is re-attached afterwards" has "$LOG" "exec tmux new-session -A -s 'work'"
check_not "ssh is not run by tmux-ssh itself" grep -q '^ssh ' "$LOG"

rm "$LOG"
TMUX=$T/none,1,0 TMUX_SSH_TERM=foot "$bindir/tmux-ssh" host.example
check "TMUX_SSH_TERM sets the terminal type" has "$LOG" "TERM='foot'"

finish
