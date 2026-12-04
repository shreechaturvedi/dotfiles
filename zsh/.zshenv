# keep the first occurrence only, so re-prepending a dir moves it to the front
typeset -gU PATH path FPATH fpath

export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
export ZDOTDIR="${ZDOTDIR:-$XDG_CONFIG_HOME/zsh}"
export HISTFILE="${HISTFILE:-$XDG_STATE_HOME/zsh/history}"

for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  [[ -x $_brew ]] && { eval "$($_brew shellenv)"; break; }
done
unset _brew

# Homebrew python@3.11 as default python3/pip3 (ahead of brew's python@3.15)
[[ -d /opt/homebrew/opt/python@3.11/libexec/bin ]] && export PATH="/opt/homebrew/opt/python@3.11/libexec/bin:$PATH"

# Homebrew ruby (keg-only) ahead of macOS's 2.6, which is too old for ruby-lsp,
# plus the dir where its `gem install` puts executables
[[ -d /opt/homebrew/opt/ruby/bin ]] && export PATH="/opt/homebrew/opt/ruby/bin:/opt/homebrew/lib/ruby/gems/4.0.0/bin:$PATH"

for _d in "$HOME/.bun/bin" "$HOME/bin" "$HOME/.local/bin"; do
  [[ -d $_d ]] && export PATH="$_d:$PATH"
done
unset _d
