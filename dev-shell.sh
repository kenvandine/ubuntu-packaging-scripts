#!/bin/bash

CONTAINER_NAME="$1"
HOST_UID=$(id -u)
HOST_GID=$(id -g)
HOST_USER=$(whoami)

if [ -z "$CONTAINER_NAME" ]; then
    echo "❌ Error: No container name provided."
    lxc list -c ns4t --format table
    exit 1
fi

lxc start "$CONTAINER_NAME" 2>/dev/null
lxc exec "$CONTAINER_NAME" -- mkdir -p /run/user/$HOST_UID
lxc exec "$CONTAINER_NAME" -- chown $HOST_UID:$HOST_GID /run/user/$HOST_UID

if [ -n "$SSH_AUTH_SOCK" ]; then
    lxc config device remove "$CONTAINER_NAME" ssh-agent 2>/dev/null
    lxc config device add "$CONTAINER_NAME" ssh-agent proxy \
        connect="$SSH_AUTH_SOCK" listen="/run/user/$HOST_UID/ssh-agent" \
        bind=container mode=0600 uid=$HOST_UID gid=$HOST_GID 2>/dev/null
    # Look for both possible names
    SSH_ENV="export SSH_AUTH_SOCK=\$(ls /run/user/$HOST_UID/ssh-agent /run/user/$HOST_UID/openssh_agent 2>/dev/null | head -n 1);"
fi

GPG_SOCK=$(gpgconf --list-dirs agent-socket)
if [ -n "$GPG_SOCK" ]; then
    lxc config device remove "$CONTAINER_NAME" gpg-agent 2>/dev/null
    lxc config device add "$CONTAINER_NAME" gpg-agent proxy \
        connect="$GPG_SOCK" listen="/run/user/$HOST_UID/gnupg/S.gpg-agent" \
        bind=container mode=0600 uid=$HOST_UID gid=$HOST_GID 2>/dev/null
fi

lxc config device add "$CONTAINER_NAME" gpu gpu 2>/dev/null
if [ -n "$DISPLAY" ]; then
    xhost +local:root > /dev/null 2>&1
fi

echo "🐚 Entering $CONTAINER_NAME as $HOST_USER..."

lxc exec "$CONTAINER_NAME" -- sudo \
    --user "$HOST_USER" \
    --login \
    env \
    TERM="$TERM" \
    DISPLAY="$DISPLAY" \
    WAYLAND_DISPLAY="$WAYLAND_DISPLAY" \
    XDG_RUNTIME_DIR="/run/user/$HOST_UID" \
    bash -c "$SSH_ENV [ -f ~/.bashrc ] && source ~/.bashrc; exec bash"
