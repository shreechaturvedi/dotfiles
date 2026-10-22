# okteto dev container only (see okteto/setup.sh and ~/src/.bashrc.local).
[[ -n ${OKTETO_NAMESPACE:-} ]] || return 0

# The build helpers from the pod's ~/.bashrc (ccmk, cmk, ct, j, jsd, fmt, ...),
# dumped by bash just before it switched to zsh.
[[ -r ~/.cache/okteto-bash-functions.zsh ]] && source ~/.cache/okteto-bash-functions.zsh

# Same safety aliases as the pod's ~/.bashrc; everything here runs as root.
alias rm='rm -i' cp='cp -i' mv='mv -i'
