#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Helper for the custom ":" prompt (see tmux.conf and prompt-bind.sh).
# The typed text lives in @ptext; this script derives the rest from it:
#   analyze  validity of the first word (@pstate: empty|partial|exact|bad)
#            and the completion ghost (@psuggest)
#   tab      complete / cycle the first word through matching commands
#   up|down  walk through the history file
#   hist     append @ptext to the history file
get() { tmux show -gqv "$1" 2>/dev/null; }
hist_file=${XDG_STATE_HOME:-$HOME/.local/state}/tmux/prompt-history

# Every command name and alias, one per line.
cmds() {
  tmux list-commands -F '#{command_list_name} #{command_list_alias}' |
    tr ' ' '\n' | sed '/^$/d' | LC_ALL=C sort -u
}
# Commands starting with $1.
matches() { cmds | W=$1 awk 'index($0, ENVIRON["W"]) == 1'; }
# same, without the word itself (what Tab can still add)
longer() { matches "$1" | W=$1 awk '$0 != ENVIRON["W"]'; }
refresh() {
  for c in $(tmux list-clients -F '#{client_name}'); do tmux refresh-client -S -t "$c"; done
}

analyze() {
  text=$(get @ptext)
  state=empty
  sug=
  if [ -n "$text" ]; then
    word=${text%% *}
    case $text in *' '*) arg=1 ;; *) arg= ;; esac
    if cmds | W=$word awk '$0 == ENVIRON["W"] { f = 1 } END { exit !f }'; then
      state=exact
    elif [ -z "$arg" ] && [ -n "$(matches "$word" | head -n1)" ]; then
      state=partial
    else
      state=bad
    fi
    if [ -z "$arg" ] && [ "$state" != bad ]; then
      first=$(matches "$word" | awk -v w="$word" '$0 != w { print; exit }')
      [ -n "$first" ] && sug=${first#"$word"}
    fi
  fi
  # a newer keystroke will run its own analysis
  [ "$(get @ptext)" = "$text" ] || return 0
  tmux set -g @pstate "$state" \; set -g @psuggest "$sug"
  refresh
}

tab() {
  text=$(get @ptext)
  case $text in ''|*' '*) return 0 ;; esac
  base=$(get @ptabbase)
  if [ -z "$base" ]; then base=$text; idx=0; else idx=$(( $(get @ptabi) + 1 )); fi
  list=$(longer "$base")
  n=$(printf '%s\n' "$list" | grep -c .)
  [ "$n" -gt 0 ] || return 0
  idx=$(( idx % n ))
  pick=$(printf '%s\n' "$list" | sed -n "$((idx + 1))p")
  if [ "$n" -eq 1 ]; then
    tmux set -g @ptext "$pick " \; set -gu @ptabbase
  else
    tmux set -g @ptext "$pick" \; set -g @ptabbase "$base" \; set -g @ptabi "$idx"
  fi
  analyze
}

hist() {
  text=$(get @ptext)
  [ -n "$text" ] || return 0
  mkdir -p "$(dirname "$hist_file")"
  [ "$(tail -n1 "$hist_file" 2>/dev/null)" = "$text" ] && return 0
  printf '%s\n' "$text" >> "$hist_file"
  tail -n 500 "$hist_file" > "$hist_file.tmp" && mv "$hist_file.tmp" "$hist_file"
}

up() {
  [ -s "$hist_file" ] || return 0
  total=$(wc -l < "$hist_file")
  i=$(get @phi)
  if [ -z "$i" ]; then tmux set -g @pdraft "$(get @ptext)"; i=$((total + 1)); fi
  [ "$i" -gt 1 ] && i=$((i - 1))
  tmux set -g @phi "$i" \; set -g @ptext "$(sed -n "${i}p" "$hist_file")" \; set -gu @ptabbase
  analyze
}

down() {
  i=$(get @phi)
  [ -n "$i" ] || return 0
  total=$(wc -l < "$hist_file")
  if [ "$i" -ge "$total" ]; then
    tmux set -g @ptext "$(get @pdraft)" \; set -gu @phi \; set -gu @ptabbase
  else
    i=$((i + 1))
    tmux set -g @phi "$i" \; set -g @ptext "$(sed -n "${i}p" "$hist_file")" \; set -gu @ptabbase
  fi
  analyze
}

case $1 in
  analyze) analyze ;;
  tab) tab ;;
  up) up ;;
  down) down ;;
  hist) hist ;;
esac
exit 0
