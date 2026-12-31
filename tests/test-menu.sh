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

# VPN, with a stub systemctl: office is up, lab is down.
stub systemctl 'echo "$*" >>"$LOG.systemctl"
case "$1 $2" in
  "is-active openvpn-client@office.service") echo active ;;
  "is-active "*) echo inactive; exit 3 ;;
  "start "* | "stop "*) exit "${SYSTEMCTL_STATUS:-0}" ;;
esac'
OPENVPN_CLIENT_DIR=$T/vpn
export OPENVPN_CLIENT_DIR
m vpn
check "a directory that cannot be listed is reported" disabled "Cannot list $T/vpn"
mkdir "$T/vpn"
m vpn
check "a directory without a VPN is reported" disabled "No VPN in $T/vpn"
for f in office.conf lab.conf "bad name.conf" notes.txt; do : >"$T/vpn/$f"; done
m network
out=$(item VPN)
check "the network menu names the VPN up" says office
check "and opens the VPN menu" says "menu.sh client0 vpn"
m vpn
out=$(item office)
check "a VPN up is marked" says "]up"
check "choosing it toggles it" says "menu.sh client0 vpn-toggle office"
out=$(item lab)
check "a VPN down is marked" says "]down"
check_not "a name that is not plain is left out" has "$LOG" "bad name"
m vpn-toggle office
check "a VPN up is stopped" has "$LOG.systemctl" "stop openvpn-client@office.service"
check "and reported down" has "$LOG" "VPN office down"
m vpn-toggle lab
check "a VPN down is started" has "$LOG.systemctl" "start openvpn-client@lab.service"
check "and reported up" has "$LOG" "VPN lab up"
SYSTEMCTL_STATUS=1 m vpn-toggle lab
check "a failed start is reported" has "$LOG" "VPN lab: start failed"

# Bluetooth and Mixer: popups, disabled without their program.
m session
check "without bluetooth its item is disabled" disabled Bluetooth
check "without mixer its item is disabled" disabled Mixer
stub bluetooth 'exit 0'
stub mixer 'exit 0'
m session
check_not "with bluetooth its item is enabled" disabled Bluetooth
out=$(item Bluetooth)
check "it opens the program in a popup" says "display-popup -E -w 72 -h 20"
check "found on the PATH" says "$T/stubs/bluetooth"
out=$(item Mixer)
check "the mixer too" says_re "display-popup -E -w 80 -h 22 .*$T/stubs/mixer"

# Applications menu.
m apps
check "the applications menu is shown at the top" grep -qx 0 "$LOG"
check "without an editor its item is disabled" disabled Editor
VISUAL='vi -e' m apps
check "an editor with arguments is not used" disabled Editor
stub myedit 'exit 0'
VISUAL=myedit m apps
out=$(item Editor)
check "VISUAL names the editor" says_re "new-window .* -n editor myedit"
stub editor 'exit 0'
VISUAL=myedit m apps
out=$(item Editor)
check "the editor command comes first" says_re "new-window .* -n editor editor"
check_not "and its item is enabled" disabled Editor

finish
