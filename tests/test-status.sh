#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of the status line segments, run as tmux runs them: the client is a
# process whose environment is read from /proc.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
tools date tr awk sleep
date_text=$(date '+%d %b')

# Two clients: one over SSH (documentation addresses), one local.
env SSH_CONNECTION='198.51.100.7 50000 192.0.2.10 22' sleep 60 &
remote=$!
sleep 60 &
here=$!
vnc_pid=
trap 'kill $remote $here $vnc_pid 2>/dev/null; rm -rf "$T"' EXIT
sleep 0.2

out=$("$libdir/ssh-ip.sh" "$remote")
check "an SSH client shows the address of the server" says " 192.0.2.10 "
check_not "and not the address of the client" says 198.51.100.7
out=$("$libdir/ssh-ip.sh" "$here" '#073642' '#268bd2')
check "a local client shows no address" says_re "^#\[fg=#073642,bg=#268bd2\][^ ]*$"

out=$("$libdir/status-right.sh" "$here" foot main 0)
check "the date is shown" says " $date_text "
check "the time is shown" says_re " [0-2][0-9]:[0-5][0-9] "
check "the segments start from the bar colour" says_re "^#\[fg=#073642,bg=#002b36\]"
out=$("$libdir/status-right.sh" "$here" foot main 1)
check "after a flash they start from its colour" says_re "^#\[fg=#073642,bg=#268bd2\]"
out=$("$libdir/status-right.sh" "$remote" foot main 0)
check "the SSH address comes before the date" says_re " 192\.0\.2\.10 .* $date_text "

# Compact clients: their own bar already shows the date and the time.
out=$("$libdir/status-right.sh" "$here" alacritty main 0)
check_not "Alacritty gets no date" says " $date_text "
out=$("$libdir/status-right.sh" "$here" foot vnc-rfb-local 0)
check_not "the session vnc-rfb-local gets no date" says " $date_text "
env TIGERVNC_X_CLIENT_SHELL=1 sleep 60 &
vnc_pid=$!
sleep 0.2
out=$("$libdir/status-right.sh" "$vnc_pid" foot main 0)
check_not "the TigerVNC-X client shell gets no date" says " $date_text "

finish
