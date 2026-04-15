#!/bin/bash

# Configuration
CONTAINER_NAME="${1:-dev-devel}"
IMAGE="ubuntu-daily:devel"
PACKAGES="git git-ubuntu build-essential curl vim wget pkg-config devscripts git-buildpackage gnome-pkg-tools ubuntu-dev-tools npm nodejs"
HOST_UID=$(id -u)
HOST_GID=$(id -g)
HOST_USER=$(whoami)

sudo chmod +x "/home/$HOST_USER"
lxc delete -f "$CONTAINER_NAME" 2>/dev/null

echo "🚀 Creating LXD container: $CONTAINER_NAME..."

lxc init "$IMAGE" "$CONTAINER_NAME" || exit 1

lxc config device add "$CONTAINER_NAME" homedir disk \
    source="/home/$HOST_USER" \
    path="/home/$HOST_USER" \
    shift=true

lxc start "$CONTAINER_NAME"

echo "🌐 Waiting for initialization..."
lxc exec "$CONTAINER_NAME" -- cloud-init status --wait

echo "👤 Renaming container user to $HOST_USER and aligning UID to $HOST_UID..."
lxc exec "$CONTAINER_NAME" -- usermod -l "$HOST_USER" ubuntu
lxc exec "$CONTAINER_NAME" -- usermod -d "/home/$HOST_USER" -m "$HOST_USER"
lxc exec "$CONTAINER_NAME" -- groupmod -n "$HOST_USER" ubuntu
lxc exec "$CONTAINER_NAME" -- sed -i "s/1000/$HOST_UID/g" /etc/passwd
lxc exec "$CONTAINER_NAME" -- sed -i "s/1000/$HOST_GID/g" /etc/group

echo "$HOST_USER ALL=(ALL) NOPASSWD:ALL" | lxc exec "$CONTAINER_NAME" -- tee "/etc/sudoers.d/90-$HOST_USER"

echo "📦 Installing tools..."
lxc exec "$CONTAINER_NAME" -- apt-get update
lxc exec "$CONTAINER_NAME" -- apt-get install -y $PACKAGES

echo "🔍 Final Check: $(lxc exec "$CONTAINER_NAME" -- whoami) @ $(lxc exec "$CONTAINER_NAME" -- pwd)"
