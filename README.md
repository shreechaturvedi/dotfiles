# dotfiles

kitty, zsh, starship, tmux, neovim. Linux and macOS.

```sh
git clone https://github.com/ShreeChaturvedi/dotfiles ~/dotfiles && ~/dotfiles/install.sh
```

## okteto

This repo lives in `~/src/dotfiles` (with `~/dotfiles` symlinked to it) so okteto
syncs it into the dev pod. `~/src/.bashrc.local` runs [`okteto/setup.sh`](okteto/setup.sh)
once per pod, then interactive shells switch from bash to zsh.
