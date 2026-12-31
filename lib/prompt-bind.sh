#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Builds the "cmd" key table of the custom ":" prompt. Every printable key
# appends itself to @ptext inside tmux (no script involved), so fast typing
# can never lose a character. Run from tmux.conf after all other binds.
dir='@LIBDIR@'
P="$dir/prompt.sh"
# keys that leave the prompt: forget the text and the flag
cancel='set -gu @ptext ; set -gu @pstate ; set -gu @psuggest ; set -gu @ptabbase ; set -gu @phi ; set -gu @prompt ; refresh-client -S'
# Enter on text: remember it, run it (run-shell -C keeps the client context, so
# errors show as messages), then let prompt-done.sh restore the bar
run="run-shell '$P hist' ; set -g @prompt 2 ; refresh-client -S ; run-shell -C \"#{@ptext}\" ; set -gu @ptext ; set -gu @pstate ; set -gu @psuggest ; set -gu @ptabbase ; set -gu @phi ; run-shell -b -d 0.15 '$dir/prompt-done.sh done'"

tmux unbind-key -a -T cmd 2>/dev/null

# key, text appended (as a format string)
bindchar() {
  tmux bind -T cmd -- "$1" set -gF @ptext "#{@ptext}$2" '\;' set -gu @ptabbase '\;' \
    refresh-client -S '\;' run-shell -b "$P analyze" '\;' switch-client -T cmd
}
for c in a b c d e f g h i j k l m n o p q r s t u v w x y z \
         A B C D E F G H I J K L M N O P Q R S T U V W X Y Z \
         0 1 2 3 4 5 6 7 8 9 \
         '!' '"' '$' '%' '&' "'" '(' ')' '*' '+' ',' '-' '.' '/' ':' '<' '=' '>' '?' '@' \
         '[' ']' '^' '_' '`' '{' '|' '}' '~' 'é' 'è' 'à' 'ç' 'ù' 'ê' 'â' 'î' 'ô' 'û'; do
  bindchar "$c" "$c"
done
bindchar '#' '##'
# shellcheck disable=SC1003
bindchar '\' '\'
# an argument ending in ";" would split the tmux command line, so build it
bindchar '\;' '#{s/x/;/:x}'
bindchar Space ' '

tmux bind -T cmd BSpace set -gF @ptext '#{s/.$//:@ptext}' '\;' set -gu @ptabbase '\;' \
  refresh-client -S '\;' run-shell -b "$P analyze" '\;' switch-client -T cmd
tmux bind -T cmd C-w set -gF @ptext '#{s/[^ ]* *$//:@ptext}' '\;' set -gu @ptabbase '\;' \
  refresh-client -S '\;' run-shell -b "$P analyze" '\;' switch-client -T cmd
tmux bind -T cmd C-u set -g @ptext '' '\;' set -gu @ptabbase '\;' \
  refresh-client -S '\;' run-shell -b "$P analyze" '\;' switch-client -T cmd
tmux bind -T cmd Tab run-shell "$P tab" '\;' refresh-client -S '\;' switch-client -T cmd
tmux bind -T cmd Up run-shell "$P up" '\;' refresh-client -S '\;' switch-client -T cmd
tmux bind -T cmd Down run-shell "$P down" '\;' refresh-client -S '\;' switch-client -T cmd
tmux bind -T cmd Enter if-shell -F '#{==:#{@ptext},}' "$cancel" "$run"
tmux bind -T cmd Escape "$cancel"
tmux bind -T cmd C-c "$cancel"
tmux bind -T cmd C-g "$cancel"
# anything else (function keys, mouse...) is swallowed
tmux bind -T cmd Any switch-client -T cmd
exit 0
