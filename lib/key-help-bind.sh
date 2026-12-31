#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>
#
# Binds every key of the prefix table in the "help" key table so that
# pressing it there describes it via key-help.sh. Run from tmux.conf.
dir='@LIBDIR@'
tmux list-keys -T prefix -F "#{key_string}" | while IFS= read -r k; do
  [ "$k" = Any ] && continue
  [ "$k" = ";" ] && k='\;'
  tmux bind -T help -- "$k" set -g @qkey "$k" '\;' run-shell -b "$dir/key-help.sh"
done
