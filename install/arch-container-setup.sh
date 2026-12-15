#!/usr/bin/env bash
# Install Podman and rootless Docker with on-demand Docker socket activation.
set -euo pipefail

if [[ ${EUID} -eq 0 ]]; then
  echo "Run this script as your regular user, not with sudo." >&2
  exit 1
fi

container_user="$(id -un)"

echo "==> Installing Podman and Docker tooling"
sudo pacman -S --needed --noconfirm \
  podman \
  podman-compose \
  docker \
  docker-compose \
  docker-buildx

yay -S --needed --noconfirm docker-rootless-extras

# Fresh Arch users normally get these ranges automatically; add them only if
# this account does not already have the 65,536 IDs required by rootless mode.
if ! awk -F: -v user="$container_user" \
  '$1 == user && $3 ~ /^[0-9]+$/ && $3 >= 65536 { found = 1 } END { exit !found }' \
  /etc/subuid; then
  sudo usermod --add-subuids 100000-165535 "$container_user"
fi
if ! awk -F: -v user="$container_user" \
  '$1 == user && $3 ~ /^[0-9]+$/ && $3 >= 65536 { found = 1 } END { exit !found }' \
  /etc/subgid; then
  sudo usermod --add-subgids 100000-165535 "$container_user"
fi

# Keep the regular docker command pointed at rootless Docker. This socket is
# distinct from Podman's /run/user/$UID/podman/podman.sock.
docker_socket="unix:///run/user/$(id -u)/docker.sock"
docker context create rootless \
  --description "Rootless Docker Engine" \
  --docker "host=$docker_socket" >/dev/null
docker context use rootless >/dev/null

# Prefer the native Podman Compose provider; `docker compose` remains Docker.
compose_config_dir="$HOME/.config/containers/containers.conf.d"
compose_config="$compose_config_dir/90-dotfiles-podman-compose.conf"
mkdir -p "$compose_config_dir"
cat > "$compose_config" <<'EOF'
[engine]
compose_providers = ["/usr/bin/podman-compose"]
EOF

# The enabled user socket starts dockerd only when a Docker client connects.
systemctl --user enable --now docker.socket

echo
echo "Container engines are ready:"
echo "  podman run --rm docker.io/library/hello-world"
echo "  docker run --rm hello-world"
echo "  podman compose up   # Podman engine"
echo "  docker compose up   # Docker engine"
