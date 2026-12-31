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

# Every private sequence foot sends is a tmux user key with the same number,
# bound to an action.
conf=$datadir/tmux.conf
seqs=$(sed -n 's/^\\x1b\[\(90[0-9][0-9]\)~=.*/\1/p' "$ini")
check "the window and pane sequences are there" test "$(echo "$seqs" | grep -c .)" -ge 14
for seq in $seqs; do
  n=$((1$seq - 19000))
  check "the sequence $seq is the user key $n" \
    grep -Eq "^set -s user-keys\[$n\] +\"\\\\e\[$seq~\"" "$conf"
  check "the user key $n is bound" grep -Eq "^bind -n .* User$n " "$conf"
done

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
