#!/usr/bin/env bash
# Make the okteto dev container (Rocky Linux 9, root) feel like the Mac: zsh +
# starship + nvim + the CLI tools the zsh config expects, with configs linked
# from this repo. ~/src/.bashrc.local runs this once per pod (only ~/src
# survives a pod restart). Safe to re-run; skips whatever is already in place.
set -euo pipefail

DOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="$HOME/.local/bin"
OPT="$HOME/.local/opt"
NVIM_VERSION=0.12.6 # same as Homebrew's on the Mac
mkdir -p "$BIN" "$OPT"
export PATH="$BIN:$PATH"

step() { printf '  %s\n' "$*"; }

# EPEL packages
pkgs=(fzf fd-find bat zoxide zsh-autosuggestions zsh-syntax-highlighting)
mapfile -t missing < <(rpm -q "${pkgs[@]}" | awk '/is not installed/ {print $2}')
if ((${#missing[@]})); then
  step "dnf install ${missing[*]}"
  dnf -y -q install "${missing[@]}" >/dev/null
fi

# GitHub release binaries (the EPEL builds are missing or far too old)
gh="https://github.com"
if ! nvim --version 2>/dev/null | grep -q "^NVIM v$NVIM_VERSION$"; then
  step "nvim $NVIM_VERSION"
  rm -rf "$OPT/nvim-linux-x86_64"
  curl -fsSL "$gh/neovim/neovim/releases/download/v$NVIM_VERSION/nvim-linux-x86_64.tar.gz" | tar -xz -C "$OPT"
  ln -sfn "$OPT/nvim-linux-x86_64/bin/nvim" "$BIN/nvim"
fi
if ! command -v starship >/dev/null; then
  step "starship"
  curl -fsSL "$gh/starship/starship/releases/latest/download/starship-x86_64-unknown-linux-musl.tar.gz" | tar -xz -C "$BIN"
fi
if ! command -v eza >/dev/null; then
  step "eza"
  curl -fsSL "$gh/eza-community/eza/releases/latest/download/eza_x86_64-unknown-linux-musl.tar.gz" | tar -xz -C "$BIN"
fi

# Python LSP for nvim (lua/lsp.lua)
if ! command -v basedpyright-langserver >/dev/null; then
  step "basedpyright"
  PIP_ROOT_USER_ACTION=ignore python3 -m pip install -q --user --disable-pip-version-check basedpyright
fi

# Configs: the same symlinks install.sh makes on the Mac
step "linking configs"
bash "$DOT/install.sh" --no-brew >/dev/null

# nvim plugins at the lockfile's commits. lazy.nvim goes first: init.lua's
# bootstrap would clone its older `stable` tag, and lazy then rewrites
# lazy-lock.json, which syncs back to the Mac.
step "nvim plugins"
lazy="$HOME/.local/share/nvim/lazy/lazy.nvim"
lock=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["lazy.nvim"]["commit"])' "$DOT/nvim/lazy-lock.json")
[ -d "$lazy" ] || git clone -q --filter=blob:none "$gh/folke/lazy.nvim" "$lazy"
if [ "$(git -C "$lazy" rev-parse HEAD)" != "$lock" ]; then
  git -C "$lazy" fetch -q origin && git -C "$lazy" checkout -q "$lock"
fi
nvim --headless "+Lazy! restore" +qa >/dev/null 2>&1

# nvim bundles the c, lua, markdown, query, vim and vimdoc parsers; cpp has to
# be built. The tree-sitter CLI's releases need a newer glibc than Rocky 9 has,
# so compile the revision nvim-treesitter pins and lay it out the way its
# installer does (parser, revision marker, queries link).
site="$HOME/.local/share/nvim/site"
for lang in cpp; do
  info=$(nvim --headless -c "lua local i = require('nvim-treesitter.parsers').$lang.install_info; io.stdout:write(i.url .. ' ' .. i.revision)" +qa 2>/dev/null)
  url=${info% *} rev=${info#* }
  [ "$(cat "$site/parser-info/$lang.revision" 2>/dev/null)" = "$rev" ] && continue
  step "treesitter $lang parser"
  src=$(mktemp -d)
  curl -fsSL "$url/archive/$rev.tar.gz" | tar -xz -C "$src" --strip-components=1
  mkdir -p "$site/parser" "$site/parser-info" "$site/queries"
  scanner=()
  [ -f "$src/src/scanner.c" ] && scanner=("$src/src/scanner.c")
  cc -O2 -fPIC -shared -I "$src/src" "$src/src/parser.c" "${scanner[@]}" -o "$site/parser/$lang.so"
  printf '%s' "$rev" > "$site/parser-info/$lang.revision"
  ln -sfn "$HOME/.local/share/nvim/lazy/nvim-treesitter/runtime/queries/$lang" "$site/queries/$lang"
  rm -rf "$src"
done

step "done"
