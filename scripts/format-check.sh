#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Checks the formatting of the files given, without rewriting anything: a
# script parses with the shell of its shebang (sh -n, bash -n); every file is
# indented with spaces (no tab), has no trailing blank, no carriage return and
# ends with a newline. It only needs a shell, grep and tail.
# Usage: format-check.sh <file>...
status=0
tab=$(printf '\t')
cr=$(printf '\r')

bad() {
  echo "format-check: $1" >&2
  status=1
}

for f in "$@"; do
  if [ ! -f "$f" ]; then
    bad "$f: no such file"
    continue
  fi
  read -r first <"$f"
  case $first in
    '#!/bin/sh' | '#!/usr/bin/env sh') sh -n "$f" || bad "$f: sh syntax error" ;;
    '#!/bin/bash' | '#!/usr/bin/env bash') bash -n "$f" || bad "$f: bash syntax error" ;;
    '#!'*) bad "$f: unexpected shebang $first" ;;
  esac
  if grep -n "$tab" "$f" >/dev/null; then
    bad "$f: tab at line $(grep -n "$tab" "$f" | head -n 1 | cut -d: -f1)"
  fi
  if grep -n "[ $tab]\$" "$f" >/dev/null; then
    bad "$f: trailing blank at line $(grep -n "[ $tab]\$" "$f" | head -n 1 | cut -d: -f1)"
  fi
  if grep "$cr" "$f" >/dev/null; then
    bad "$f: carriage return"
  fi
  if [ -s "$f" ] && [ -n "$(tail -c 1 "$f")" ]; then
    bad "$f: no newline at the end"
  fi
done
exit $status
