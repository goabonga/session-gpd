#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Stages `make install` under DESTDIR and checks what it ships, then that
# `make uninstall` removes it.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
PATH=$PATH:$REAL_PATH
stage=$T/stage
make --no-print-directory install BUILD="$T/build" DESTDIR="$stage" PREFIX=/usr SYSCONFDIR=/etc >/dev/null
check_eq "make install succeeds" 0 $?

check "the launcher is executable" test -x "$stage/usr/bin/session-gpd"
page=$stage/usr/share/man/man1/session-gpd.1
check "the manual page has its title" grep -q '^\.TH SESSION-GPD 1 ' "$page"
check "the manual page has a NAME section" grep -q '^\.SH NAME' "$page"
check "the configuration file is installed" test -f "$stage/etc/session-gpd.conf"
check_not "the shipped configuration sets no key" grep -q '^[^#]' "$stage/etc/session-gpd.conf"
check "the launcher reads /etc" has "$stage/usr/bin/session-gpd" "sysconfdir='/etc'"
check "foot.ini is installed" test -f "$stage/usr/share/session-gpd/foot.ini"
check "the launcher reads /usr/share/session-gpd" has "$stage/usr/bin/session-gpd" "datadir='/usr/share/session-gpd'"
check "tmux.conf is installed" test -f "$stage/usr/share/session-gpd/tmux.conf"
check "tmux-session is executable" test -x "$stage/usr/lib/session-gpd/tmux-session"
check "the launcher finds its helpers" has "$stage/usr/bin/session-gpd" "libdir='/usr/lib/session-gpd'"
check "the example user file is installed" test -f "$stage/usr/share/session-gpd/examples/tmux.conf"
check "tmux-ssh is executable" test -x "$stage/usr/bin/tmux-ssh"
check "the keyd example is installed" test -f "$stage/usr/share/session-gpd/examples/keyd.conf"
check "the keyd example sends F13" has "$stage/usr/share/session-gpd/examples/keyd.conf" "macro(f13)"
# Every helper the installed files name exists, and no path is left to fill.
grep -rhoE '/usr/lib/session-gpd/[A-Za-z0-9._-]+' "$stage" | sort -u >"$T/helpers"
while read -r f; do
  check "$f is installed" test -x "$stage$f"
done <"$T/helpers"
check_not "no placeholder is left" grep -rqE '@[A-Z]+DIR@' "$stage"

make --no-print-directory uninstall BUILD="$T/build" DESTDIR="$stage" PREFIX=/usr SYSCONFDIR=/etc >/dev/null 2>&1
check_eq "make uninstall succeeds" 0 $?
check_eq "nothing is left but directories" "" "$(find "$stage" ! -type d)"
check_not "the directories of session-gpd are removed" test -e "$stage/usr/lib/session-gpd"
check_not "its data directory too" test -e "$stage/usr/share/session-gpd"

finish
