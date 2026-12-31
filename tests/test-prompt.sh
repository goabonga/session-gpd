#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Tests of the command prompt in a private tmux server: its key table, the
# analysis of the typed text, the completion and the history.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
tools tmux date tr awk sort head tail wc cksum sleep dirname mv
tmux_start "$datadir/tmux.conf"
# p <action>: runs prompt.sh inside the server, as its key bindings do.
p() { t run-shell "$libdir/prompt.sh $1"; }
opt() { t show -gqv "$1"; }
type_text() { t set -g @ptext "$1"; }

out=$(t list-keys -T prefix :)
check "C-a : opens the prompt" says "@prompt 1"
check "and switches to its key table" says "switch-client -T cmd"
out=$(t list-keys -T cmd)
check "a letter appends itself to the text" says_re 'cmd +a +set-option -[gF]+ @ptext "?#\{@ptext\}a'
check "Enter runs the text" says_re 'cmd +Enter .*run-shell -C'
check "Escape leaves the prompt" says_re 'cmd +Escape +set-option -gu @ptext'
check "Tab completes" says_re "cmd +Tab +run-shell \"?$libdir/prompt.sh tab"

# Analysis of the first word.
type_text ''
p analyze
check_eq "no text is empty" empty "$(opt @pstate)"
type_text new-w
p analyze
check_eq "the start of a command is partial" partial "$(opt @pstate)"
check_eq "and its end is suggested" indow "$(opt @psuggest)"
type_text new-window
p analyze
check_eq "a command is exact" exact "$(opt @pstate)"
check_eq "and nothing is suggested" "" "$(opt @psuggest)"
type_text 'neww -d'
p analyze
check_eq "an alias with arguments is exact" exact "$(opt @pstate)"
type_text zzz
p analyze
check_eq "an unknown word is bad" bad "$(opt @pstate)"
type_text 'new-w -d'
p analyze
check_eq "a partial word followed by an argument is bad" bad "$(opt @pstate)"

# Completion.
type_text kill-ses
p tab
check_eq "Tab completes a single match and adds a space" "kill-session " "$(opt @ptext)"
type_text kill-s
p tab
check_eq "Tab picks the first of several matches" kill-server "$(opt @ptext)"
p tab
check_eq "Tab again picks the next one" kill-session "$(opt @ptext)"
p tab
check_eq "and cycles" kill-server "$(opt @ptext)"
type_text 'new-window -'
p tab
check_eq "Tab leaves the arguments alone" "new-window -" "$(opt @ptext)"

# History.
history=$HOME/.local/state/tmux/prompt-history
type_text 'display-message one'
p hist
type_text 'display-message two'
p hist
p hist
check_eq "the history keeps each command once in a row" 2 "$(wc -l <"$history" | tr -d ' ')"
type_text draft
p up
check_eq "Up recalls the last command" "display-message two" "$(opt @ptext)"
p up
check_eq "Up again recalls the one before" "display-message one" "$(opt @ptext)"
p up
check_eq "Up stops at the oldest" "display-message one" "$(opt @ptext)"
p down
check_eq "Down comes back" "display-message two" "$(opt @ptext)"
p down
check_eq "Down past the newest restores the typed text" draft "$(opt @ptext)"

# End of a command without a message: the bar comes back at once.
t run-shell "$libdir/prompt-done.sh save"
check "the state of the message log is recorded" test -n "$(opt @msgstate)"
t set -g @prompt 2
t run-shell "$libdir/prompt-done.sh done"
check_eq "the prompt is closed" "" "$(opt @prompt)"

finish
