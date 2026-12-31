#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of the menus with a stub tmux recording the menu it is asked to show:
# one line per argument, so an item is three lines (label, key, command).
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
LOG=$T/log
export LOG
tools awk tail
stub tmux 'for a in "$@"; do printf "%s\n" "$a"; done >>"$LOG"
echo -- >>"$LOG"'
# m <menu|action> [arg...]: runs menu.sh for the client client0, with a fresh
# record.
m() {
  rm -f "$LOG"
  "$libdir/menu.sh" client0 "$@" >/dev/null 2>&1
}
# item <label>: the label, the key and the command of a menu item.
item() { grep -F -A2 -- "$1" "$LOG"; }
# disabled <label>: the item is shown but cannot be chosen.
disabled() { grep -q -- "^-.*$1" "$LOG"; }

# Session menu.
m session
check "the menu is shown" grep -qx display-menu "$LOG"
check "on the client that asked" grep -qx client0 "$LOG"
check "above the status line" grep -qx S "$LOG"
out=$(item Logout)
check "Logout detaches the client" says detach-client
out=$(item "Shut down")
check "Shut down asks first" says "confirm-before"
check "then powers off in place of the client" says 'detach-client -E "systemctl poweroff'

# Wi-Fi, with a stub busctl standing for iwd; IWD unset: no daemon.
stub busctl '[ -n "$IWD" ] || exit 1
shift
if [ "$1" = --timeout=30 ]; then shift; fi
net=/net/connman/iwd/0/4
case $1 in
  --list) printf "%s\n" /net/connman/iwd /net/connman/iwd/0 $net $net/home_psk ;;
  get-property)
    case "$3 $5" in
      "$net State") echo "s \"connected\"" ;;
      "$net ConnectedNetwork") echo "o \"$net/home_psk\"" ;;
      "$net/home_psk Name") echo "s \"home\"" ;;
      "$net/cafe_psk Name") echo "s \"cafe #1\"" ;;
      "$net/new_psk Name") echo "s \"new\"" ;;
      "$net/home_psk Connected") echo "b true" ;;
      *" Connected") echo "b false" ;;
      "$net/new_psk KnownNetwork") echo "o \"/\"" ;;
      *" KnownNetwork") echo "o \"/net/connman/iwd/known\"" ;;
      *) exit 1 ;;
    esac
    ;;
  call)
    echo "$5 $3" >>"$LOG.busctl"
    case $5 in
      GetOrderedNetworks) echo "a(on) 3 \"$net/home_psk\" -5000 \"$net/cafe_psk\" -7500 \"$net/new_psk\" -9000" ;;
      Connect) exit "${CONNECT_STATUS:-0}" ;;
    esac
    ;;
esac'
net=/net/connman/iwd/0/4
m session
out=$(item Network)
check "the session menu opens the network menu" says "menu.sh client0 network"
m network
out=$(item Wi-Fi)
check "without iwd the network menu says so" says "no device"
m wifi
check "and the Wi-Fi menu flashes it" has "$LOG" "No Wi-Fi device"
check_not "instead of a menu" grep -qx display-menu "$LOG"
IWD=1
export IWD
m network
out=$(item Wi-Fi)
check "the network menu shows the state of the station" says connected
check "and opens the Wi-Fi menu" says "menu.sh client0 wifi"
m wifi
out=$(item "home")
check "the connected network is marked" says "connected"
check "choosing it disconnects" says "menu.sh client0 wifi-disconnect"
out=$(item "cafe ##1")
check "a known network connects" says "menu.sh client0 wifi-connect $net/cafe_psk"
check "a network never used is disabled" disabled new
m wifi-connect "$net/cafe_psk"
check "a connection is asked to iwd" has "$LOG.busctl" "Connect $net/cafe_psk"
check "and reported" has "$LOG" "Connected to cafe #1"
CONNECT_STATUS=1 m wifi-connect "$net/cafe_psk"
check "a failed connection is reported" has "$LOG" "Connection to cafe #1 failed"
m wifi-disconnect
check "a disconnection is asked to iwd" has "$LOG.busctl" "Disconnect $net"
check "and reported" has "$LOG" "Disconnected from home"

finish
