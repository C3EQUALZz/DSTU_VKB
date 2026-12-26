#!/bin/bash
set -eu
cd "$HOME"
session=siem-monitor
if ! tmux has-session -t "$session" 2>/dev/null; then
  tmux new-session -d -x 140 -y 38 -s "$session" \
    'watch -t -n 2 python3 pane.py 1h'
  tmux split-window -h -t "$session:0.0" \
    'watch -t -n 2 python3 pane.py sshd'
  tmux split-window -v -t "$session:0.0" \
    'watch -t -n 5 python3 pane.py maxpatrol-agent'
  tmux split-window -v -t "$session:0.2" \
    'watch -t -n 2 python3 pane.py 24h'
  tmux select-pane -t "$session:0.0"
fi
if [[ ${1:-} != --start ]]; then
  exec tmux attach -t "$session"
fi
