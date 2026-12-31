#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Menus of the session. Usage: menu.sh <client> <menu|action> [arg...]
#   session: Menu key, bottom right above the status line.
# Logout only detaches the foot client: tmux, then foot and cage exit and the
# login shell logs out, while the tmux sessions keep running. Shut down runs in
# place of the client (detach-client -E) so that it belongs to the active local
# login session (polkit), not to the session that started the tmux server.
client=$1

# Bottom right, like the session menu; -c so that a submenu opens on the same
# client.
menu() { tmux display-menu -c "$client" -x R -y S -T "#[align=centre] $1 " -- "${@:2}"; }

case $2 in
  session)
    poweroff="systemctl poweroff || { printf '\\nShut down failed, Enter to go back to tmux '; read _; exec tmux attach-session; }"
    items=()
    menu Session "${items[@]}" \
      $'\U000f0343  Logout' l detach-client \
      $'\U000f0425  Shut down' s "confirm-before -p \"Shut down? (y/n)\" { detach-client -E \"$poweroff\" }"
    ;;
esac
