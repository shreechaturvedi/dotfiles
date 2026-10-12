# macOS /etc/zprofile runs path_helper after .zshenv, which moves /usr/bin and
# friends ahead of Homebrew and ~/.local/bin. Re-apply .zshenv to restore order.
[[ $OSTYPE == darwin* ]] && source "$HOME/.zshenv"
