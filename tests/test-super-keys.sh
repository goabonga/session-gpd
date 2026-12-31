#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Checks that the Super+key block of the packaged foot.ini is the one
# foot-super-keys.sh generates from the prefix table of the packaged
# tmux.conf, loaded in a private tmux server.
# With --update as second argument, rewrites the block of share/foot.ini
# instead (make super-keys).
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
ini=$datadir/foot.ini
tools tmux date awk mv cmp dirname
tmux_start "$datadir/tmux.conf"
# The tool runs inside the server, as from a pane of the session.
generate() { t run-shell "$libdir/foot-super-keys.sh $1"; }

cp "$ini" "$T/foot.ini"
generate "$T/foot.ini"
if [ "${2-}" = --update ]; then
  cp "$T/foot.ini" "$(dirname "$0")/../share/foot.ini"
  echo "share/foot.ini: Super+key block regenerated"
  exit 0
fi
check "the packaged block matches the prefix table (else: make super-keys)" cmp -s "$T/foot.ini" "$ini"
check "c is sent as C-a c" grep -q '^\\x01\\x63=Mod4+c ' "$ini"
check "an uppercase key takes Shift" grep -q '^\\x01\\x44=Mod4+Shift+d ' "$ini"
check "a symbol is named by its keysym" grep -q '^\\x01\\x7c=Mod4+bar ' "$ini"
check_eq "a combination bound elsewhere in the file is left alone" 1 "$(grep -c '=Mod4+n ' "$ini")"

# A file without the block gets it at the end of [text-bindings].
sed '/^# BEGIN Super+key/,/^# END Super+key/d' "$ini" >"$T/first.ini"
check_not "the block is removed for the test" grep -q '^\\x01' "$T/first.ini"
generate "$T/first.ini"
check_eq "a first run adds every binding" "$(grep -c '^\\x01' "$ini")" "$(grep -c '^\\x01' "$T/first.ini")"
check "inside [text-bindings]" \
  sh -c "sed -n '/^\[text-bindings\]/,/^\[csd\]/p' '$T/first.ini' | grep -q '^# END Super+key'"

# The default file is the user's, which must exist.
out=$(t run-shell "$libdir/foot-super-keys.sh 2>&1")
check "without a user file it says what to copy" says "copy $ini there first"

finish
