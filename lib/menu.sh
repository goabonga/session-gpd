#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Menus of the session. Usage: menu.sh <client> <menu|action> [arg...]
#   session: Menu key, bottom right above the status line.
#            Network submenu: Wi-Fi through iwd over D-Bus.
#            VPN: one openvpn-client@<name> unit per
#            /etc/openvpn/client/<name>.conf (the directory must be listable
#            by the user, through an ACL for instance).
#            Bluetooth (package bluetooth-gpd, needs at least 60x12) and
#            Mixer (package mixer-gpd) open in a popup.
#            SSH submenu: the persistent connections of Remote SSH.
#   apps:    long press on Super (keyd), top right.
#            Remote submenu. Remote SSH lists the hosts of ~/.ssh/config and
#            connects to one in a persistent session: the client runs ssh in
#            the session of the destination of a dedicated tmux server
#            (tmux -L ssh), then comes back to its session here.
#            Another host goes through a form (address, user, "Permanent"
#            adds it to ~/.ssh/config).
# Logout only detaches the foot client: tmux, then foot and cage exit and the
# login shell logs out, while the tmux sessions keep running. Shut down runs in
# place of the client (detach-client -E) so that it belongs to the active local
# login session (polkit), not to the session that started the tmux server.
# An item whose program is not installed is shown disabled.
client=$1
self='@LIBDIR@/menu.sh'
form='@LIBDIR@/form.sh'
# OPENVPN_CLIENT_DIR is /etc/openvpn/client, for tests.
vpn_dir=${OPENVPN_CLIENT_DIR:-/etc/openvpn/client}
# Configuration of the dedicated tmux server of the SSH connections, optional.
ssh_conf=~/.config/session-gpd/ssh.conf

have() { command -v "$1" >/dev/null 2>&1; }
# off <program>: "-" (a disabled menu item) when the program is not installed.
off() { have "$1" || printf -- -; }
# Bottom right, like the session menu; -c so that a submenu opens on the same
# client.
menu() { tmux display-menu -c "$client" -x R -y S -T "#[align=centre] $1 " -- "${@:2}"; }
submenu() { printf 'run-shell -b "%s %q %s %s"' "$self" "$client" "$1" "${2:-}"; }
action() { printf 'run-shell -b "%s %q %s %s"' "$self" "$client" "$1" "${2:-}"; }
# popup_program <program> <width> <height> <title>: opens the program in a
# popup.
popup_program() {
  printf 'display-popup -E -w %d -h %d -T "#[align=centre] %s " %q' \
    "$2" "$3" "$4" "$(command -v "$1")"
}
# Top right, like the applications menu, for it and its submenus.
top_menu() { tmux display-menu -c "$client" -x R -y 0 -T "#[align=centre] $1 " -- "${@:2}"; }
# popup <width> <height> <title> <action> [arg]: runs "menu.sh <client>
# <action> [arg]" in a popup (forms).
popup() {
  printf 'display-popup -E -w %d -h %d -T "#[align=centre] %s " "%s %q %s %s"' \
    "$1" "$2" "$3" "$self" "$client" "$4" "${5:-}"
}

# SSH. Host names of ~/.ssh/config (no patterns; only plain names, as they go
# into tmux and shell commands).
ssh_hosts() {
  awk 'tolower($1) == "host" { for (i = 2; i <= NF; i++) print $i }' ~/.ssh/config 2>/dev/null |
    grep -E '^[A-Za-z0-9_.@:-]+$' | awk '!seen[$0]++'
}
# Session of a destination in the dedicated server.
ssh_session() { echo "${1//[^A-Za-z0-9_@-]/_}"; }
# Single-quoted for sh.
sq() { printf "'%s'" "${1//\'/\'\\\'\'}"; }
# ssh_connect <destination>: the client runs ssh in the session of the
# destination of the dedicated server (tmux -L ssh, configured by
# ~/.config/session-gpd/ssh.conf when that file exists), created or
# re-attached, then comes back to its session here.
ssh_connect() {
  local dest=$1 back sock here pane cmd conf=
  back=$(tmux display -p -c "$client" '#{session_name}')
  # The session's environment unsets SSH_AUTH_SOCK: gpg-agent's.
  sock=${SSH_AUTH_SOCK:-$(gpgconf --list-dirs agent-ssh-socket 2>/dev/null)}
  [[ -r $ssh_conf ]] && conf=" -f $(sq "$ssh_conf")"
  # pinentry on the ssh pane, in text mode; a widely available terminfo; a
  # failure kept visible.
  # shellcheck disable=SC2016
  here='env -u DISPLAY -u WAYLAND_DISPLAY XDG_SESSION_TYPE=tty GPG_TTY=$(tty) gpg-connect-agent updatestartuptty /bye >/dev/null 2>&1'
  pane="$here
TERM=$(sq "${TMUX_SSH_TERM:-xterm-256color}") ssh \"\$@\"
[ \$? -eq 255 ] && { printf '\\n[ssh] ssh failed (255), Enter to go back to tmux '; read _; }"
  cmd="tmux -L ssh$conf new-session -A -D -s $(sq "$(ssh_session "$dest")") \\
  ${sock:+-e SSH_AUTH_SOCK=$(sq "$sock") }-- sh -c $(sq "$pane") sh $(sq "$dest")
exec tmux new-session -A -s $(sq "$back")"
  tmux detach-client -t "$client" -E "$cmd"
}
# flash <message> [seconds]
flash() {
  tmux set -g @flash "$1" \; refresh-client -S \; \
    run-shell -b -d "${2:-3}" "tmux set -gu @flash \\; refresh-client -S"
}

# iwd over D-Bus (the user must be allowed by iwd's bus policy: group wheel or
# netdev).
iwd() { busctl --system "$@" 2>/dev/null; }
prop() { iwd get-property net.connman.iwd "$1" "$2" "$3" | sed 's/^[a-z] //; s/^"//; s/"$//'; }
station() {
  local p
  for p in $(iwd --list tree net.connman.iwd | grep -E '^/net/connman/iwd/[0-9]+/[0-9]+$'); do
    [[ -n $(prop "$p" net.connman.iwd.Station State) ]] && { echo "$p"; return; }
  done
}
# Signal (dBm * 100) to an icon, four levels.
signal_icon() {
  if (( $1 >= -6000 )); then echo $'\U000f0928'
  elif (( $1 >= -7000 )); then echo $'\U000f0925'
  elif (( $1 >= -8000 )); then echo $'\U000f0922'
  else echo $'\U000f091f'; fi
}

# VPN names from the config files; only plain names, as they go into tmux
# commands.
vpns() {
  local f n
  for f in "$vpn_dir"/*.conf; do
    [[ -e $f ]] || continue
    n=${f##*/}; n=${n%.conf}
    [[ $n =~ ^[A-Za-z0-9_.-]+$ ]] && echo "$n"
  done
}
vpn_state() { systemctl is-active "openvpn-client@$1.service"; }

case $2 in
  session)
    poweroff="systemctl poweroff || { printf '\\nShut down failed, Enter to go back to tmux '; read _; exec tmux attach-session; }"
    items=()
    items+=($'\U000f0002  Network' n "$(submenu network)")
    items+=("$(off bluetooth)"$'\U000f00af  Bluetooth' b "$(popup_program bluetooth 72 20 Bluetooth)")
    items+=($'\U000f08c0  SSH' h "$(submenu ssh)")
    items+=("$(off mixer)"$'\U000f057e  Mixer' m "$(popup_program mixer 80 22 Mixer)")
    items+=('')
    menu Session "${items[@]}" \
      $'\U000f0343  Logout' l detach-client \
      $'\U000f0425  Shut down' s "confirm-before -p \"Shut down? (y/n)\" { detach-client -E \"$poweroff\" }"
    ;;
  network)
    st=$(station)
    if [[ -n $st ]]; then wifi=$(prop "$st" net.connman.iwd.Station State); else wifi="no device"; fi
    items=("$(printf '\U000f05a9  Wi-Fi  #[fg=#586e75]%s' "$wifi")" w "$(submenu wifi)")
    # Names of the VPNs up, else "down".
    up=()
    for n in $(vpns); do [[ $(vpn_state "$n") == active ]] && up+=("$n"); done
    vpn_label=${up[*]:-down}
    items+=("$(printf '\U000f0582  VPN    #[fg=#586e75]%s' "$vpn_label")" v "$(submenu vpn)")
    menu Network "${items[@]}"
    ;;
  wifi)
    st=$(station)
    [[ -n $st ]] || { flash "No Wi-Fi device"; exit; }
    # Networks in range, best signal first: the connected one disconnects, a
    # known one connects, others (passphrase needed: iwctl) are disabled.
    items=()
    # shellcheck disable=SC2046
    set -- $(iwd call net.connman.iwd "$st" net.connman.iwd.Station GetOrderedNetworks)
    shift 2
    while (( $# >= 2 )); do
      path=${1//\"/} sig=$2; shift 2
      name=$(prop "$path" net.connman.iwd.Network Name); name=${name//#/##}
      icon=$(signal_icon "$sig")
      if [[ $(prop "$path" net.connman.iwd.Network Connected) == true ]]; then
        items+=("$icon  $name  #[fg=#859900]connected" d "$(action wifi-disconnect)")
      elif [[ $(prop "$path" net.connman.iwd.Network KnownNetwork) != / ]]; then
        items+=("$icon  $name" '' "$(action wifi-connect "$path")")
      else
        items+=("-$icon  $name" '' '')
      fi
    done
    (( ${#items[@]} )) || items=($'-\U000f05aa  No network in range' '' '')
    menu Wi-Fi "${items[@]}"
    ;;
  wifi-disconnect)
    name=$(prop "$(prop "$(station)" net.connman.iwd.Station ConnectedNetwork)" net.connman.iwd.Network Name)
    if iwd call net.connman.iwd "$(station)" net.connman.iwd.Station Disconnect; then
      flash $'\U000f05aa'"  Disconnected from $name"
    else
      flash "Wi-Fi disconnect failed"
    fi
    ;;
  wifi-connect)
    name=$(prop "$3" net.connman.iwd.Network Name)
    flash $'\U000f05a9'"  Connecting to $name..."
    if iwd --timeout=30 call net.connman.iwd "$3" net.connman.iwd.Network Connect; then
      flash $'\U000f05a9'"  Connected to $name"
    else
      flash "Connection to $name failed"
    fi
    ;;
  vpn)
    # One item per VPN, up/down toggle.
    items=()
    i=0
    for n in $(vpns); do
      i=$(( i + 1 ))
      case $(vpn_state "$n") in
        active)     label=$'\U000f033e'"  $n  #[fg=#859900]up" ;;
        activating) label=$'\U000f033f'"  $n  #[fg=#b58900]connecting" ;;
        *)          label=$'\U000f033f'"  $n  #[fg=#586e75]down" ;;
      esac
      k=; (( i < 10 )) && k=$i   # 1..9 as shortcuts
      items+=("$label" "$k" "$(action vpn-toggle "$n")")
    done
    if [[ ! -r $vpn_dir || ! -x $vpn_dir ]]; then
      items=("-Cannot list $vpn_dir" '' '')
    elif (( ! ${#items[@]} )); then
      items=("-No VPN in $vpn_dir" '' '')
    fi
    menu VPN "${items[@]}"
    ;;
  ssh)
    # Sessions of the dedicated server (tmux -L ssh): attach one in place of
    # the client, which comes back to this session afterwards.
    back=$(tmux display -p -c "$client" '#{session_name}')
    items=()
    while IFS=' ' read -r name attached; do
      [[ $name =~ ^[A-Za-z0-9_@-]+$ ]] || continue
      if [[ $attached == 0 ]]; then state='#[fg=#586e75]detached'; else state='#[fg=#859900]attached'; fi
      cmd="tmux -L ssh attach-session -d -t '$name'; exec tmux new-session -A -s '${back//\'/}'"
      items+=($'\U000f08c0'"  $name  $state" '' "detach-client -E \"$cmd\"")
    done < <(tmux -L ssh list-sessions -F '#{session_name} #{session_attached}' 2>/dev/null)
    (( ${#items[@]} )) || items=($'-\U000f08c0  No SSH session' '' '')
    menu SSH "${items[@]}"
    ;;
  vpn-toggle)
    n=$3 unit=openvpn-client@$3.service
    case $(vpn_state "$n") in
      active|activating)
        if systemctl stop "$unit"; then flash $'\U000f033f'"  VPN $n down"; else flash "VPN $n: stop failed"; fi ;;
      *)
        flash $'\U000f0582'"  VPN $n connecting..."
        if systemctl start "$unit"; then flash $'\U000f033e'"  VPN $n up"
        else flash "VPN $n: start failed (journalctl -u $unit)"; fi ;;
    esac
    ;;
  apps)
    # Editor: the "editor" command when there is one, else $VISUAL, else
    # $EDITOR (only plain commands, as they go into a tmux command).
    editor=
    for e in editor "${VISUAL:-}" "${EDITOR:-}"; do
      [[ $e =~ ^[A-Za-z0-9_./+-]+$ ]] && have "$e" && { editor=$e; break; }
    done
    items=("$([[ -n $editor ]] || printf -- -)"$'\U000f03eb  Editor' e "new-window -c \"#{pane_current_path}\" -n editor $editor")
    items+=($'\U000f048b  Remote' r "$(submenu remote)")
    top_menu Applications "${items[@]}"
    ;;
  remote)
    items=()
    items+=("$(off ssh)"$'\U000f08c0  Remote SSH' s "$(submenu remote-ssh)")
    top_menu Remote "${items[@]}"
    ;;
  remote-ssh)
    # Hosts of ~/.ssh/config, with the user and address ssh resolves for them
    # (ssh -G) and whether the dedicated server already holds a session for
    # them.
    items=()
    i=0
    while read -r h; do
      i=$(( i + 1 ))
      dest=$(ssh -G "$h" 2>/dev/null </dev/null | awk '$1 == "user" { u = $2 } $1 == "hostname" { a = $2 } END { print u "@" a }')
      state=
      tmux -L ssh has-session -t "=$(ssh_session "$h")" 2>/dev/null && state='  #[fg=#859900]open'
      k=; (( i < 10 )) && k=$i   # 1..9 as shortcuts
      items+=($'\U000f08c0'"  $h  #[fg=#586e75]$dest$state" "$k" "$(action ssh-connect "$h")")
    done < <(ssh_hosts)
    (( ${#items[@]} )) || items=($'-\U000f08c0  No host in ~/.ssh/config' '' '')
    # Then a form for a host not listed.
    items+=('' $'\U000f0415  Other host...' o "$(popup 46 13 "Remote SSH" remote-ssh-form)")
    top_menu "Remote SSH" "${items[@]}"
    ;;
  remote-ssh-form)
    exec "$form" "$client" remote-ssh-connect Address= User= +Permanent=0
    ;;
  remote-ssh-connect)
    addr=$3 user=$4 permanent=$5
    if [[ ! $addr =~ ^[A-Za-z0-9_.:-]+$ ]]; then flash "Remote SSH: invalid address ${addr:-(empty)}"; exit; fi
    if [[ ! $user =~ ^[A-Za-z0-9_.-]*$ ]]; then flash "Remote SSH: invalid user $user"; exit; fi
    dest=${user:+$user@}$addr
    if [[ $permanent == 1 ]]; then
      # The address becomes the Host name, in the style of the file.
      if ssh_hosts | grep -qxF -- "$addr"; then
        flash "Remote SSH: $addr already in ~/.ssh/config, not added" 5
      else
        f=~/.ssh/config
        [[ -d ~/.ssh ]] || mkdir -m 700 ~/.ssh
        # One blank line before the block, whatever the file ends with.
        sep=
        if [[ -s $f ]]; then
          [[ -n $(tail -c1 "$f") ]] && sep+=$'\n'
          [[ -n $(tail -n1 "$f") ]] && sep+=$'\n'
        fi
        { printf %s "$sep"
          printf 'Host %s\n    HostName %s\n' "$addr" "$addr"
          [[ -n $user ]] && printf '    User %s\n' "$user"
        } >> "$f"
        dest=$addr
      fi
    fi
    ssh_connect "$dest"
    ;;
  ssh-connect)
    ssh_connect "$3"
    ;;
esac
