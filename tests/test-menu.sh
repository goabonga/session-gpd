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
tools tr head
stub tmux 'for a in "$@"; do printf "%s\n" "$a"; done >>"$LOG"
echo -- >>"$LOG"
case " $* " in
  *" display -p "*session_name*) echo main ;;
  *" display -p "*client_pid*) echo "$CLIENT_PID" ;;
  *" -L ssh has-session "*) case $* in *=alpha) exit 0 ;; esac; exit 1 ;;
  *" -L ssh list-sessions "*) cat "$SSH_SESSIONS" 2>/dev/null ;;
esac'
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
  "--user is-active") echo "${REMOTE_I3:-inactive}" ;;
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

# Remote SSH, with a stub ssh; addresses of the documentation ranges.
stub ssh 'if [ "$1" = -G ]; then printf "user bob\nhostname 192.0.2.10\n"; exit 0; fi
echo "$*" >>"$LOG.ssh"
exit "${SSH_STATUS:-0}"'
m apps
out=$(item Remote)
check "the applications menu opens the remote menu" says "menu.sh client0 remote"
m remote
out=$(item "Remote SSH")
check "the remote menu opens the hosts" says "menu.sh client0 remote-ssh"
m remote-ssh
check "without a configuration no host is listed" disabled "No host in ~/.ssh/config"
mkdir -p "$HOME/.ssh"
printf 'Host alpha beta\n    HostName 192.0.2.10\nHost *.example !gamma\n    User bob\nhost alpha\n' >"$HOME/.ssh/config"
m remote-ssh
out=$(item alpha)
check "a host is listed with what ssh resolves" says "bob@192.0.2.10"
check "a host with a session is marked open" says "]open"
check "choosing it connects" says "menu.sh client0 ssh-connect alpha"
check_eq "a host is listed once" 1 "$(grep -c '  alpha  ' "$LOG")"
out=$(item beta)
check_not "a host without a session is not marked" says "]open"
check_not "patterns are left out" has "$LOG" example
m ssh-connect alpha
check "connecting replaces the client" grep -qx -- -E "$LOG"
check "with ssh in the session of the host" has "$LOG" "tmux -L ssh new-session -A -D -s 'alpha' "
check "then the session it came from" has "$LOG" "exec tmux new-session -A -s 'main'"
check_not "no agent socket is passed when none is known" has "$LOG" SSH_AUTH_SOCK
SSH_AUTH_SOCK=/run/agent m ssh-connect alpha
check "the agent socket is passed" has "$LOG" "-e SSH_AUTH_SOCK='/run/agent' "
mkdir -p "$HOME/.config/session-gpd"
: >"$HOME/.config/session-gpd/ssh.conf"
m ssh-connect alpha
check "the user's ssh.conf configures the server" \
  has "$LOG" "tmux -L ssh -f '$HOME/.config/session-gpd/ssh.conf' new-session"
rm "$T/stubs/ssh"
m remote
check "without ssh the item is disabled" disabled "Remote SSH"
stub ssh 'if [ "$1" = -G ]; then printf "user bob\nhostname 192.0.2.10\n"; exit 0; fi
echo "$*" >>"$LOG.ssh"
exit "${SSH_STATUS:-0}"'

# Another host: the values of the form (address, user, permanent).
m remote-ssh
out=$(item "Other host")
check "another host opens a form in a popup" says_re "display-popup -E .*menu.sh client0 remote-ssh-form"
m remote-ssh-connect 'bad host' bob 0
check "an invalid address is refused" has "$LOG" "Remote SSH: invalid address bad host"
check_not "and nothing is connected" grep -qx -- -E "$LOG"
m remote-ssh-connect 192.0.2.7 'bob;x' 0
check "an invalid user is refused" has "$LOG" "Remote SSH: invalid user bob;x"
m remote-ssh-connect 192.0.2.7 bob 0
check "a valid host is connected as user@address" has "$LOG" " sh 'bob@192.0.2.7'"
check_not "and not saved" has "$HOME/.ssh/config" 192.0.2.7
m remote-ssh-connect 192.0.2.7 bob 1
check "a permanent host is added to the configuration" \
  sh -c "tail -n 4 '$HOME/.ssh/config' | tr '\n' '|' | grep -qF '|Host 192.0.2.7|    HostName 192.0.2.7|    User bob|'"
check "after a blank line" sh -c "tail -n 4 '$HOME/.ssh/config' | head -n 1 | grep -qx ''"
check "and connected by its name" has "$LOG" " sh '192.0.2.7'"
m remote-ssh-connect 192.0.2.7 bob 1
check "a host already there is not added again" has "$LOG" "192.0.2.7 already in ~/.ssh/config"
check_eq "the configuration keeps one entry" 1 "$(grep -c '^Host 192.0.2.7$' "$HOME/.ssh/config")"

# SSH sessions of the dedicated server.
SSH_SESSIONS=$T/ssh-sessions
export SSH_SESSIONS
m session
out=$(item SSH)
check "the session menu opens the SSH sessions" says "menu.sh client0 ssh"
m ssh
check "without a session the menu says so" disabled "No SSH session"
printf 'alpha 0\nbeta 1\nbad;name 0\n' >"$SSH_SESSIONS"
m ssh
out=$(item alpha)
check "a detached session is marked" says "]detached"
check "choosing it attaches it in place of the client" \
  says "detach-client -E \"tmux -L ssh attach-session -d -t 'alpha'; exec tmux new-session -A -s 'main'\""
out=$(item beta)
check "an attached session is marked" says "]attached"
check_not "a name that is not plain is left out" has "$LOG" "bad;name"

# Remote VNC, with stub remote-i3 and systemd-run programs.
tools tty
stub systemd-run 'echo "$*" >>"$LOG.systemd-run"; exit "${VIEWER_STATUS:-0}"'
m remote
check "without remote-i3 the item is disabled" disabled "Remote VNC"
m remote-i3-run 192.0.2.20 5901 :1
check "and running it says what is missing" has "$LOG" "remote-i3 is not installed"
stub remote-i3 'exit 0'
m remote
out=$(item "Remote VNC")
check "with remote-i3 the item opens the machines" says "menu.sh client0 remote-vnc"
REMOTE_I3=active m remote
out=$(item "Stop remote VNC")
check "while the viewer runs the item stops it" says "menu.sh client0 remote-i3-stop"
m remote-i3-stop
check "stopping stops the user unit" has "$LOG.systemctl" "--user stop remote-i3.service"
m remote-vnc
check "without a saved machine the menu says so" disabled "No machine in"
out=$(item "Other machine")
check "another machine opens a form" says_re "display-popup -E .*menu.sh client0 remote-i3-form"
mkdir -p "$HOME/.config/remote-vnc"
printf 'REMOTE=bob@192.0.2.20\nREMOTE_DISPLAY=:2\n' >"$HOME/.config/remote-vnc/desk.conf"
m remote-vnc
out=$(item desk)
check "a saved machine shows its host and display" says "bob@192.0.2.20 :2"
check "and starts from a popup" says_re "display-popup -E .*menu.sh client0 remote-vnc-saved desk"
m remote-vnc-saved nope
check "an unknown machine is reported" has "$LOG" "Remote VNC: no machine nope"

m remote-i3-start 'bad host' 5901 :1
check "an invalid host is refused" has "$LOG" "Remote VNC: invalid host bad host"
m remote-i3-start 192.0.2.20 70000 :1
check "an invalid port is refused" has "$LOG" "Remote VNC: invalid port 70000"
m remote-i3-start 192.0.2.20 5901 1
check "an invalid display is refused" has "$LOG" "Remote VNC: display must look like :1"
check_not "nothing is remembered from refused values" test -e "$HOME/.cache/remote-i3.form"
rm -f "$LOG.ssh"
m remote-i3-start bob@192.0.2.20 5902 :2 1
check "the SSH access is checked first" has "$LOG.ssh" "-o BatchMode=yes -o ConnectTimeout=10 bob@192.0.2.20 true"
check "then the viewer is started in the background" \
  sh -c "tr '\n' ' ' <'$LOG' | grep -qF 'run-shell -b $libdir/menu.sh client0 remote-i3-run bob@192.0.2.20 5902 :2'"
check_eq "the values are remembered for the next form" "bob@192.0.2.20 5902 :2 " \
  "$(tr '\n' ' ' <"$HOME/.cache/remote-i3.form")"
check "a permanent machine is saved under its address" \
  has "$HOME/.config/remote-vnc/192.0.2.20.conf" "REMOTE=bob@192.0.2.20"
SSH_STATUS=255 m remote-i3-start bob@192.0.2.20 5902 :2
check "a failed SSH access is reported" has "$LOG" "Remote VNC: SSH to bob@192.0.2.20 failed"
check_not "and the viewer is not started" has "$LOG" remote-i3-run
m remote-vnc-saved desk
check "a saved machine starts with its values" \
  sh -c "tr '\n' ' ' <'$LOG' | grep -qF 'remote-i3-run bob@192.0.2.20 5901 :2'"

# The viewer takes its display from the client, not from the tmux server.
env -i sleep 60 &
plain=$!
env -i WAYLAND_DISPLAY=wayland-1 XDG_RUNTIME_DIR=/run/user/1000 sleep 60 &
wayland=$!
trap 'kill $plain $wayland 2>/dev/null; rm -rf "$T"' EXIT
tools sleep
sleep 0.2
CLIENT_PID=$plain m remote-i3-run 192.0.2.20 5901 :1
check "outside the session the viewer is refused" has "$LOG" "Remote VNC: run it from the session"
CLIENT_PID=$wayland m remote-i3-run 192.0.2.20 5901 :1
check "the viewer runs as a user unit" has "$LOG.systemd-run" "--user --unit=remote-i3 "
check "with the display of the client" has "$LOG.systemd-run" "-E WAYLAND_DISPLAY=wayland-1 "
check "with the values given" has "$LOG.systemd-run" "-E REMOTE=192.0.2.20 -E REMOTE_PORT=5901 -E REMOTE_DISPLAY=:1 $T/stubs/remote-i3"
check "its end is reported" has "$LOG" "Remote VNC closed"
VIEWER_STATUS=1 CLIENT_PID=$wayland m remote-i3-run 192.0.2.20 5901 :1
check "its failure is reported" has "$LOG" "Remote VNC failed"

finish
