# shellcheck shell=sh disable=SC2034
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Helpers of the test scripts, sourced by each of them. The tests run the
# staged installation given as first argument, with an empty home directory
# and a PATH holding only stub programs and the tools listed by the test:
# nothing reaches the user's files, session, network or power state.
ROOT=${1:?usage: $0 <staged root>}
bindir=$ROOT/usr/bin
libdir=$ROOT/usr/lib/session-gpd
datadir=$ROOT/usr/share/session-gpd
name=$(basename "$0" .sh)
T=$(mktemp -d)
SOCK=$T/tmux.sock
trap 'tmux_stop; rm -rf "$T"' EXIT
HOME=$T/home
mkdir -p "$HOME" "$T/stubs" "$T/tools"
export HOME
unset TMUX TMUX_PANE XDG_CONFIG_HOME XDG_STATE_HOME XDG_CACHE_HOME SSH_AUTH_SOCK SSH_CONNECTION
unset VISUAL EDITOR
# Even a tmux command run without the private socket stays in the scratch
# directory, away from the user's server.
TMUX_TMPDIR=$T
export TMUX_TMPDIR
REAL_PATH=$PATH
PATH=$T/stubs:$T/tools
export PATH
ok=0
failed=0

# tools <name>...: makes real programs reachable from the hermetic PATH.
tools() {
  for tool in "$@"; do
    real=$(PATH=$REAL_PATH command -v "$tool") || {
      echo "$name: $tool is required" >&2
      exit 2
    }
    PATH=$REAL_PATH ln -sf "$real" "$T/tools/$tool"
  done
}

# stub <name> <script>: a stub program made of the sh script given.
stub() {
  printf '#!/bin/sh\n%s\n' "$2" >"$T/stubs/$1"
  chmod +x "$T/stubs/$1"
}

# check <description> <command...>: the command succeeds.
check() {
  desc=$1
  shift
  if "$@" >/dev/null 2>&1; then
    ok=$((ok + 1))
  else
    failed=$((failed + 1))
    echo "FAIL: $name: $desc"
  fi
}

# check_not <description> <command...>: the command fails.
check_not() {
  desc=$1
  shift
  if "$@" >/dev/null 2>&1; then
    failed=$((failed + 1))
    echo "FAIL: $name: $desc"
  else
    ok=$((ok + 1))
  fi
}

# check_eq <description> <expected> <actual>
check_eq() {
  if [ "$2" = "$3" ]; then
    ok=$((ok + 1))
  else
    failed=$((failed + 1))
    echo "FAIL: $name: $1: expected '$2', got '$3'"
  fi
}

# has <file> <fixed string>: a line of the file contains the string.
has() { grep -qF -- "$2" "$1"; }

# says <fixed string>, says_re <extended regex>: the last output, $out,
# contains it.
out=
says() { printf '%s\n' "$out" | grep -qF -- "$1"; }
says_re() { printf '%s\n' "$out" | grep -Eq -- "$1"; }

# tmux_start [config]: starts a private tmux server (its own socket, a clean
# environment) with one detached session. t runs a tmux command on it.
tmux_start() {
  env -i HOME="$HOME" PATH="$PATH" TMUX_TMPDIR="$T" SHELL=/bin/sh TERM=xterm-256color LC_ALL=C.UTF-8 \
    tmux -S "$SOCK" -f "${1:-/dev/null}" new-session -d -s test -x 200 -y 50
}
t() { tmux -S "$SOCK" "$@"; }
tmux_stop() {
  if [ -S "$SOCK" ]; then tmux -S "$SOCK" kill-server 2>/dev/null; fi
  return 0
}

finish() {
  echo "$name: $ok passed, $failed failed"
  [ "$failed" -eq 0 ]
}

tools sh cat grep sed rm mkdir cp ln chmod env
