[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local

[[ -o interactive ]] || return 0

setopt prompt_percent

for config_file in "$ZDOTDIR"/conf/*.zsh; do
  source "$config_file"
done

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"


# Auto-attach to tmux for interactive terminal shells.
# Guards: not already inside tmux, not a Claude Code tool shell, not over ssh,
# not in the okteto pod (already inside the Mac's tmux), and only when
# stdin/stdout are a real terminal.
if [[ -o interactive && -z "$TMUX" && -z "$CLAUDECODE" && -z "$SSH_CONNECTION" && -z "$OKTETO_NAMESPACE" && -t 0 && -t 1 ]] \
   && command -v tmux >/dev/null; then
  _tmux_free=$(tmux list-sessions -F "#{session_attached} #{session_name}" 2>/dev/null | awk '$1==0 {print $2; exit}')
  if [[ -n "$_tmux_free" ]]; then tmux attach -t "$_tmux_free"; else tmux new; fi
  unset _tmux_free
fi
