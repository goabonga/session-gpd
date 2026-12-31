#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Form for a tmux popup (display-popup -E): text fields, checkboxes and the
# Cancel / Confirm buttons. Usage: form.sh <client> <action> Label=default...
# A label starting with "+" is a checkbox (+Label=1 checked, +Label=0 not); its
# value is 1 or 0.
# Confirm runs "menu.sh <client> <action> <value>..." (values in field order);
# Cancel / Escape flashes "Cancelled" in the status bar. Tab / Down / Up move
# between fields and buttons, Left / Right switch buttons, Space toggles a
# checkbox, Enter goes to the next field or presses the button.
client=$1 action=$2
menu='@LIBDIR@/menu.sh'
shift 2
labels=() values=() checks=()
for f in "$@"; do
  l=${f%%=*} v=${f#*=}
  if [[ $l == +* ]]; then
    labels+=("${l#+}"); checks+=(1)
    [[ $v == 1 ]] && values+=(1) || values+=(0)
  else
    labels+=("$l"); checks+=(0); values+=("$v")
  fi
done
n=${#labels[@]}
focus=0                       # 0..n-1 fields, n Cancel, n+1 Confirm
width=24                      # field width
lw=0; for l in "${labels[@]}"; do (( ${#l} > lw )) && lw=${#l}; done
col=$(( 2 + lw + 2 ))         # first column of the fields

# Solarized, same as the status bar and menus.
fg=$'\e[38;2;147;161;161m' dim=$'\e[38;2;88;110;117m' field=$'\e[48;2;7;54;66m'
accent=$'\e[48;2;252;153;0m\e[38;2;0;43;54m' bold=$'\e[1m' reset=$'\e[0m'

flash() {
  tmux set -g @flash "$1" \; refresh-client -S \; \
    run-shell -b -d 3 "tmux set -gu @flash \\; refresh-client -S"
}

# Tail of a field value that fits in the field (${v: -n} is empty when v is
# shorter than n).
visible() { local v=${values[$1]}; (( ${#v} > width )) && v=${v: -width}; printf %s "$v"; }

button() {
  if (( focus == $1 )); then printf '%s%s[ %s ]%s' "$accent" "$bold" "$2" "$reset"
  else printf '%s[ %s ]%s' "$fg" "$2" "$reset"; fi
}

# Redraws in place (no clear, which flickers): every line is rewritten whole.
draw() {
  printf '\e[?25l\e[H\n'
  local i v
  for (( i = 0; i < n; i++ )); do
    printf '  %s%-*s%s  ' "$fg" "$lw" "${labels[i]}" "$reset"
    if (( checks[i] )); then
      # [x] / [ ], highlighted when focused; the rest of the line cleared.
      printf '%s[%s]%s%*s\n\n' "$( (( focus == i )) && echo "$accent$bold" || echo "$fg")" \
        "$( (( values[i] )) && echo x || echo ' ')" "$reset" $(( width - 3 )) ''
      continue
    fi
    v=$(visible "$i")
    printf '%s%s%-*s%s\n\n' \
      "$field" "$( (( focus == i )) && echo "$fg" || echo "$dim")" "$width" "$v" "$reset"
  done
  printf '\n%*s' $(( col - 1 )) ''
  button "$n" Cancel; printf '   '; button $(( n + 1 )) Confirm
  # Cursor at the end of the focused text field, hidden on checkboxes and
  # buttons.
  if (( focus < n && ! checks[focus] )); then
    v=$(visible "$focus")
    printf '\e[%d;%dH\e[?25h' $(( 2 + focus * 2 )) $(( col + ${#v} ))
  fi
}

trap 'printf "\e[?25h"' EXIT
printf '\e[2J'
while draw; do
  IFS= read -rsn1 key || { flash Cancelled; exit 0; }
  if [[ $key == $'\e' ]]; then
    read -rsn2 -t 0.05 rest
    key+=$rest
  fi
  case $key in
    $'\e')           flash Cancelled; exit 0 ;;
    $'\t'|$'\e[B')   focus=$(( (focus + 1) % (n + 2) )) ;;
    $'\e[Z'|$'\e[A') focus=$(( (focus + n + 1) % (n + 2) )) ;;
    $'\e[C'|$'\e[D') (( focus >= n )) && focus=$(( 2 * n + 1 - focus )) ;;
    '')              # Enter
      if (( focus == n )); then flash Cancelled; exit 0
      elif (( focus == n + 1 )); then
        printf '\e[?25h'
        exec "$menu" "$client" "$action" "${values[@]}"
      else focus=$(( focus + 1 )); fi ;;
    ' ')             # Space: toggles a checkbox, else typed
      if (( focus < n && checks[focus] )); then values[focus]=$(( ! values[focus] ))
      elif (( focus < n )); then values[focus]+=' '; fi ;;
    $'\x7f'|$'\b')   (( focus < n && ! checks[focus] )) && values[focus]=${values[focus]%?} ;;
    [[:print:]])     (( focus < n && ! checks[focus] )) && values[focus]+=$key ;;
  esac
done
