#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Stages `make install` under DESTDIR and checks what it ships.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
PATH=$PATH:$REAL_PATH
stage=$T/stage
make --no-print-directory install BUILD="$T/build" DESTDIR="$stage" PREFIX=/usr >/dev/null
check_eq "make install succeeds" 0 $?

check "the launcher is executable" test -x "$stage/usr/bin/session-gpd"
page=$stage/usr/share/man/man1/session-gpd.1
check "the manual page has its title" grep -q '^\.TH SESSION-GPD 1 ' "$page"
check "the manual page has a NAME section" grep -q '^\.SH NAME' "$page"

finish
