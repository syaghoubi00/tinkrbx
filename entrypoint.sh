#!/bin/bash
set -euo pipefail

# The single persistent volume is mounted at /home; keep system state
# outside the user-owned home directory.
install -d -m 0755 -o root -g root /home /run/sshd
install -d -m 0700 -o root -g root /home/.tinkrbx /home/.tinkrbx/ssh
install -d -m 0700 -o dev -g dev /home/dev

key=/home/.tinkrbx/ssh/ssh_host_ed25519_key
if [[ ! -f "$key" ]]; then
    ssh-keygen -q -t ed25519 -N '' -f "$key"
fi

# All operations on user data, including any downloaded code, run as dev.
runuser -u dev -- env \
    HOME=/home/dev \
    SSH_AUTHORIZED_KEYS="${SSH_AUTHORIZED_KEYS:-}" \
    SSH_AUTHORIZED_KEYS_URL="${SSH_AUTHORIZED_KEYS_URL:-}" \
    DOTFILES_REPO="${DOTFILES_REPO:-}" \
    bash -euo pipefail -s <<'USER_INIT'
umask 077
cd "$HOME"
cp -r --update=none /etc/skel/. "$HOME/"
install -d -m 0700 "$HOME/.ssh"
keys="$HOME/.ssh/authorized_keys"

if [[ ${SSH_AUTHORIZED_KEYS:-} == \"*\" ]]; then
    SSH_AUTHORIZED_KEYS="${SSH_AUTHORIZED_KEYS:1:-1}"
elif [[ ${SSH_AUTHORIZED_KEYS:-} == \'*\' ]]; then
    SSH_AUTHORIZED_KEYS="${SSH_AUTHORIZED_KEYS:1:-1}"
fi

if [[ -n "$SSH_AUTHORIZED_KEYS" || -n "$SSH_AUTHORIZED_KEYS_URL" ]]; then
    tmp=$(mktemp "$HOME/.ssh/authorized_keys.XXXXXX")
    trap 'rm -f -- "$tmp"' EXIT

    if [[ -n "$SSH_AUTHORIZED_KEYS" ]]; then
        printf '%s\n' "$SSH_AUTHORIZED_KEYS" >> "$tmp"
    fi
    if [[ -n "$SSH_AUTHORIZED_KEYS_URL" ]]; then
        downloaded=$(curl --fail --silent --show-error --location \
            --proto '=https' --proto-redir '=https' \
            --connect-timeout 10 --max-time 30 \
            "$SSH_AUTHORIZED_KEYS_URL")
        if ! grep -qvE '^[[:space:]]*(#|$)' <<< "$downloaded"; then
            echo "SSH key URL returned no keys; existing authorized_keys unchanged." >&2
            exit 1
        fi
        printf '%s\n' "$downloaded" >> "$tmp"
    fi

    # Validate each nonblank, noncomment line (bare public keys only).
    count=0
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue
        if ! printf '%s\n' "$line" | ssh-keygen -l -f /dev/stdin >/dev/null 2>&1; then
            echo "Invalid SSH public key; existing authorized_keys unchanged." >&2
            exit 1
        fi
        count=$((count + 1))
    done < "$tmp"
    if (( count == 0 )); then
        echo "No SSH public keys received; existing authorized_keys unchanged." >&2
        exit 1
    fi

    chmod 0600 "$tmp"
    mv -fT -- "$tmp" "$keys"
    trap - EXIT
fi

if [[ ! -s "$keys" ]]; then
    echo "No authorized_keys found; SSH login unavailable until keys are provisioned." >&2
else
    chmod 0600 "$keys"
fi

# Optional initial checkout only. Keep it editable and never auto-pull or
# rerun an arbitrary installer when the container restarts.
repo="$HOME/.dotfiles"
if [[ -n "$DOTFILES_REPO" && ! -e "$repo" && ! -L "$repo" ]]; then
    if GIT_TERMINAL_PROMPT=0 git clone --recurse-submodules -- "$DOTFILES_REPO" "$repo"; then
        if [[ -f "$repo/install.sh" ]]; then
            DOTFILES_SKIP_PACKAGES=1 bash "$repo/install.sh" ||
                echo "Dotfiles installation failed; continuing to SSH startup." >&2
        fi
    else
        echo "Dotfiles clone failed; continuing to SSH startup." >&2
    fi
fi
USER_INIT

/usr/sbin/sshd -t
exec "$@"
