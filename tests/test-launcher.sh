#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of the launcher: its options, then the session it starts, with stub
# cage, foot and wlr-randr programs, and the configuration files.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
launcher=$bindir/session-gpd
LOG=$T/log
export LOG
tools date
stub tty 'echo /dev/tty1'
# cage runs the command that follows "-s --".
stub cage 'echo "cage $1 $2" >>"$LOG"; shift 2; exec "$@"'
stub foot 'echo "foot $*" >>"$LOG"; exit "${FOOT_STATUS:-0}"'
stub wlr-randr 'echo "wlr-randr $*" >>"$LOG"'

# Options.
check "--version prints the name and a version" \
  sh -c "'$launcher' --version | grep -Eqx 'session-gpd [0-9]+\.[0-9]+\.[0-9]+'"
check "--help prints the usage" sh -c "'$launcher' --help | grep -q '^Usage: session-gpd'"
check "-h prints the usage" sh -c "'$launcher' -h | grep -q '^Usage: session-gpd'"
"$launcher" --bogus >/dev/null 2>&1
check_eq "an unknown option exits with 2" 2 $?
"$launcher" --help --version >/dev/null 2>&1
check_eq "two arguments exit with 2" 2 $?
check_not "the options do not start the session" test -e "$LOG"

# The session.
"$launcher"
check_eq "the session exits with 0" 0 $?
check "cage is started with -s" has "$LOG" "cage -s --"
check "foot is started" grep -q '^foot' "$LOG"
check "the log names the tty" has "$HOME/.cache/session-gpd.log" "tty=/dev/tty1"
FOOT_STATUS=3 "$launcher"
check_eq "the status of the session is returned" 3 $?

# Screen rotation. run <system conf> <user conf>: starts the session with
# these configuration files (an empty string: no file) and a fresh log.
sysconf=$ROOT/etc/session-gpd.conf
userconf=$HOME/.config/session-gpd/session.conf
session_log=$HOME/.cache/session-gpd.log
cp "$sysconf" "$T/session-gpd.conf"
mkdir -p "$HOME/.config/session-gpd"
run() {
  rm -f "$LOG" "$sysconf" "$userconf"
  if [ -n "$1" ]; then printf '%b' "$1" >"$sysconf"; fi
  if [ -n "$2" ]; then printf '%b' "$2" >"$userconf"; fi
  "$launcher"
}
cp "$T/session-gpd.conf" "$sysconf"
rm -f "$LOG"
"$launcher"
check_not "the shipped configuration rotates nothing" has "$LOG" "wlr-randr"
run '' ''
check_not "no configuration file: no rotation" has "$LOG" "wlr-randr"
run 'OUTPUT=DSI-1\nTRANSFORM=270\n' ''
check "the system file sets the rotation" has "$LOG" "wlr-randr --output DSI-1 --transform 270"
check_eq "the rotation comes before foot" "wlr-randr" "$(sed -n '2s/ .*//p' "$LOG")"
run 'OUTPUT=DSI-1\nTRANSFORM=270\n' 'TRANSFORM=90\n'
check "the user file takes precedence" has "$LOG" "wlr-randr --output DSI-1 --transform 90"
run 'OUTPUT=DSI-1\nTRANSFORM=270\n' 'TRANSFORM=\n'
check_not "an empty value clears the rotation" has "$LOG" "wlr-randr"
run '' '# comment\n\n  OUTPUT = "eDP-1"  \n\tTRANSFORM='"'flipped-90'"'\n'
check "blanks, quotes and comments are accepted" has "$LOG" "wlr-randr --output eDP-1 --transform flipped-90"
run '' 'OUTPUT=HDMI-A-1\nTRANSFORM=180'
check "a last line without a newline is read" has "$LOG" "wlr-randr --output HDMI-A-1 --transform 180"
run 'OUTPUT=DSI-1\nTRANSFORM=270\n' 'TRANSFORM=45\n'
check "an invalid TRANSFORM is ignored" has "$LOG" "wlr-randr --output DSI-1 --transform 270"
check "an invalid TRANSFORM is reported" has "$session_log" "session.conf:1: invalid TRANSFORM"
run '' 'OUTPUT=DSI-1;reboot\nTRANSFORM=270\n'
check_not "an invalid OUTPUT is ignored" has "$LOG" "wlr-randr"
check "an invalid OUTPUT is reported" has "$session_log" "session.conf:1: invalid OUTPUT"
run '' 'ROTATE=1\nnonsense\n'
check "an unknown key is reported" has "$session_log" "session.conf:1: unknown key ROTATE"
check "a line without = is reported" has "$session_log" "session.conf:2: not KEY=value"
run '' 'TRANSFORM=270\n'
check_not "TRANSFORM without OUTPUT rotates nothing" has "$LOG" "wlr-randr"
check "TRANSFORM without OUTPUT is reported" has "$session_log" "TRANSFORM is set without OUTPUT"
check "foot still starts without a rotation" grep -q '^foot' "$LOG"
cp "$T/session-gpd.conf" "$sysconf"
rm -f "$userconf"

# Without cage the launcher fails and says why in its log.
rm "$T/stubs/cage"
"$launcher"
check_eq "a missing cage exits with 127" 127 $?
check "a missing cage is logged" grep -q 'cage.*not found' "$HOME/.cache/session-gpd.log"

finish
