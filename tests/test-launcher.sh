#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of the launcher: its options, then the session it starts, with stub
# cage and foot programs.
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

# Without cage the launcher fails and says why in its log.
rm "$T/stubs/cage"
"$launcher"
check_eq "a missing cage exits with 127" 127 $?
check "a missing cage is logged" grep -q 'cage.*not found' "$HOME/.cache/session-gpd.log"

finish
