#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of the foot configuration: the packaged file is valid for foot, and
# the launcher gives foot the packaged file or the user's.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
ini=$datadir/foot.ini
userini=$HOME/.config/session-gpd/foot.ini
tools foot date

check "the packaged foot.ini is valid" foot --check-config --config="$ini"
mkdir -p "$HOME/.config/session-gpd"
printf 'include=%s\nfont=monospace:size=12\n' "$ini" >"$userini"
check "a user file including the packaged one is valid" foot --check-config --config="$userini"
rm "$userini"

# The file the launcher gives to foot.
LOG=$T/log
export LOG
stub tty 'echo /dev/tty1'
stub cage 'shift 2; exec "$@"'
stub foot 'echo "foot $*" >>"$LOG"'
"$bindir/session-gpd"
check "the packaged file by default" has "$LOG" "foot --config=$ini"
printf '[main]\nfont=monospace:size=12\n' >"$userini"
rm "$LOG"
"$bindir/session-gpd"
check "the user file when there is one" has "$LOG" "foot --config=$userini"

finish
