#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of the status line segments, run as tmux runs them: the client is a
# process whose environment is read from /proc.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
tools date tr awk sleep
tools sort tail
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

# Volume: mixer (mixer-gpd) on the GPD Pocket card, amixer otherwise.
LOG=$T/log
export LOG
cards=$T/cards
ASOUND_CARDS=$cards
export ASOUND_CARDS
echo ' 0 [PCH            ]: HDA-Intel - HDA Intel PCH' >"$cards"
check_eq "no mixer program: no segment" "" "$("$libdir/volume.sh")"
stub amixer 'echo "amixer $*" >>"$LOG"; cat "$AMIXER_OUT" 2>/dev/null'
AMIXER_OUT=$T/amixer.out
export AMIXER_OUT
check_eq "no control: no segment" "" "$("$libdir/volume.sh")"
printf '  Front Left: Playback 40 [62%%] [on]\n  Front Right: Playback 38 [60%%] [on]\n' >"$AMIXER_OUT"
out=$("$libdir/volume.sh")
check "the loudest channel is shown" says " 62% "
check "amixer reads Master" has "$LOG" "amixer sget Master"
check "an audible level is in the normal colour" says "fg=#93a1a1,"
printf '  Front Left: Playback 40 [62%%] [off]\n  Front Right: Playback 38 [60%%] [off]\n' >"$AMIXER_OUT"
out=$("$libdir/volume.sh" '#123456')
check "a muted control is dimmed" says "fg=#586e75,"
check "the segment starts from the previous colour" says_re "^#\[fg=#073642,bg=#123456\]"
printf '  Front Left: Playback 40 [62%%] [on]\n  Front Right: Playback 38 [60%%] [off]\n' >"$AMIXER_OUT"
out=$("$libdir/volume.sh")
check "one channel on is not muted" says "fg=#93a1a1,"

echo ' 1 [chtrt5645      ]: chtrt5645 - chtrt5645' >"$cards"
rm "$LOG"
printf '  Mono: Playback 87 [50%%] [on]\n' >"$AMIXER_OUT"
out=$("$libdir/volume.sh")
check "on the GPD Pocket card amixer reads DAC1" has "$LOG" "amixer -c chtrt5645 sget DAC1"
check "and its level is shown" says " 50% "
stub mixer 'echo "mixer $*" >>"$LOG"; echo "${MIXER_OUT-41 on}"'
rm "$LOG"
out=$("$libdir/volume.sh")
check "mixer is preferred there" has "$LOG" "mixer --card sysdefault:chtrt5645 --get DAC1"
check_not "and amixer is not run" has "$LOG" "amixer"
check "the level of mixer is shown" says " 41% "
out=$(MIXER_OUT='30 off' "$libdir/volume.sh")
check "mixer reporting off is dimmed" says_re "fg=#586e75,.* 30% "
out=$(MIXER_OUT='- -' "$libdir/volume.sh")
check "without a level from mixer, amixer is used" says " 50% "

out=$("$libdir/status-right.sh" "$here" foot main 0)
check "the volume follows the time" says_re " [0-2][0-9]:[0-5][0-9] .* 41% "

finish
