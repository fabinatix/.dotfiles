#!/usr/bin/env bash
# Generic Arch Linux bootstrap shared by every machine.
# Optional setup:
#   arch-container-setup.sh
#   arch-nordvpn-setup.sh
# Hardware- and host-specific steps:
#   arch-secure-boot-setup.sh
#   arch-nvidia-setup.sh
#   arch-printer-setup.sh
set -euo pipefail

dotfiles_ssh_dir="$HOME/.dotfiles/ssh"
required_ssh_files=(
  "$dotfiles_ssh_dir/config"
  "$dotfiles_ssh_dir/known_hosts"
  "$dotfiles_ssh_dir/id_ed25519.age"
  "$dotfiles_ssh_dir/id_ed25519.pub"
  "$dotfiles_ssh_dir/id_ed25519_github_auth.age"
  "$dotfiles_ssh_dir/id_ed25519_github_auth.pub"
  "$dotfiles_ssh_dir/id_ed25519_signing.age"
  "$dotfiles_ssh_dir/id_ed25519_signing.pub"
)
for key_file in "${required_ssh_files[@]}"; do
  if [[ ! -f "$key_file" ]]; then
    echo "Missing $key_file." >&2
    echo "Ensure the SSH key files are present in ~/.dotfiles/ssh before running this installer." >&2
    exit 1
  fi
done

regular_ssh_key="$HOME/.ssh/id_ed25519"
github_auth_key="$HOME/.ssh/id_ed25519_github_auth"
github_signing_key="$HOME/.ssh/id_ed25519_signing"

sudo -v
sudo pacman -Syu --noconfirm
sudo pacman -S --needed --noconfirm - < "$(dirname "${BASH_SOURCE[0]}")/pkglist"

# Build yay for AUR access
if ! command -v yay >/dev/null 2>&1; then
  git clone https://aur.archlinux.org/yay.git "$HOME/yay"
  cd "$HOME/yay"
  makepkg -si --needed --noconfirm
  cd "$HOME"
  rm -rf "$HOME/yay"
fi

# Setting up SSH
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
cd "$HOME/.ssh"
cp -a "$dotfiles_ssh_dir/." "$HOME/.ssh"
chmod 600 "$HOME/.ssh/config"
chmod 600 "$HOME/.ssh/known_hosts"

decrypt_ssh_key() {
  local encrypted_key="$1"
  local private_key="$2"
  local key_label="$3"
  local temporary_key

  temporary_key="$(mktemp "$HOME/.ssh/.ssh-key.XXXXXX")"

  echo "Decrypting $key_label SSH key..."
  for attempt in 1 2 3; do
    if age -d "$encrypted_key" > "$temporary_key"; then
      mv "$temporary_key" "$private_key"
      chmod 600 "$private_key"
      rm "$encrypted_key"
      return 0
    fi
    if [[ "$attempt" -eq 3 ]]; then
      rm -f "$temporary_key"
      echo "Failed to decrypt $key_label SSH key after 3 attempts." >&2
      return 1
    fi
    echo "Wrong passphrase (attempt $attempt/3). Try again..."
  done
}

decrypt_ssh_key "$HOME/.ssh/id_ed25519.age" "$regular_ssh_key" "regular"
decrypt_ssh_key "$HOME/.ssh/id_ed25519_github_auth.age" "$github_auth_key" "GitHub authentication"
decrypt_ssh_key "$HOME/.ssh/id_ed25519_signing.age" "$github_signing_key" "GitHub signing"

# Start the ssh agent and test ssh authentication
systemctl --user enable --now ssh-agent.socket
export SSH_AUTH_SOCK="${XDG_RUNTIME_DIR}/ssh-agent.socket"
echo "Testing GitHub SSH authentication..."
ssh -i "$github_auth_key" -o IdentitiesOnly=yes -T git@github.com || true
rm -rf "$HOME/.dotfiles"

# Clone and stow dotfiles
git clone -b main git@github.com:fabinatix/.dotfiles.git "$HOME/.dotfiles/"
cd "$HOME/.dotfiles/"
git submodule update --init private
stow btop fastfetch hypr kitty nmtui nvim screenshot starship tmux waybar wofi xdg

# Chromium defaults before the first launch. Chromium rewrites Preferences
# afterwards, so this is a one-shot copy rather than a stow package.
mkdir -p "$HOME/.config/chromium/Default"
if [[ ! -f "$HOME/.config/chromium-flags.conf" ]]; then
  cp "$HOME/.dotfiles/install/chromium/chromium-flags.conf" "$HOME/.config/chromium-flags.conf"
fi
if [[ ! -f "$HOME/.config/chromium/Default/Preferences" ]]; then
  cp "$HOME/.dotfiles/install/chromium/initial-preferences.json" \
    "$HOME/.config/chromium/Default/Preferences"
fi

# rpi-imager's packaged desktop entry hangs under Hyprland when Qt picks XWayland.
rpi_imager_desktop="/usr/share/applications/com.raspberrypi.rpi-imager.desktop"
if [[ -f "$rpi_imager_desktop" ]]; then
  mkdir -p "$HOME/.local/share/applications"
  sed 's|^Exec=|Exec=env -u DISPLAY QT_QPA_PLATFORM=wayland |' \
    "$rpi_imager_desktop" > "$HOME/.local/share/applications/com.raspberrypi.rpi-imager.desktop"
fi

git clone -b main git@github.com:fabinatix/.dotfiles-personal.git "$HOME/.dotfiles-personal/"
cd "$HOME/.dotfiles-personal/"
rm -f "$HOME/.bashrc" "$HOME/.bash_profile"
stow bashrc git fonts
fc-cache -fv
source "$HOME/.bashrc"

# Install and use latest node LTS release as well as latest npm
eval "$(fnm env --use-on-cd --shell bash)"
fnm install --lts --use
fnm default "$(fnm current)"
npm install --global npm@latest

# Enable several services
systemctl --user enable --now hyprpolkitagent.service
systemctl --user enable --now syncthing.service
sudo systemctl enable --now tailscaled.service

# Install tmux plugin manager
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm

# Dark mode as default
gsettings set org.gnome.desktop.interface color-scheme prefer-dark

# Install sdkman for managing jdks and sdks (rcupdate=false: do not append to the stowed .bashrc)
bash -c '
  curl -s "https://get.sdkman.io?ci=true&rcupdate=false" | bash
  source "$HOME/.sdkman/bin/sdkman-init.sh"
  sdk install java 17.0.20-tem
  sdk install java 21-tem
  sdk install java 25-tem
  sdk install java 26-tem
  sdk default java 25-tem
  sdk install maven
'

# Installing other AUR packages
yay -S --noconfirm \
    bruno-bin \
    localsend-bin \

# Other
mkdir -p "$HOME/projects/"
mkdir -p "$HOME/downloads"
mkdir -p "$HOME/vaults"

echo
install_optional_services=n
if [[ -t 0 ]]; then
  read -r -p "Install optional components (container engines, NordVPN)? [y/N] " \
    install_optional_services
fi
if [[ "${install_optional_services}" =~ ^[Yy]$ ]]; then
  "$HOME/.dotfiles/install/arch-container-setup.sh"
  "$HOME/.dotfiles/install/arch-nordvpn-setup.sh"
fi

echo
echo "========================================"
echo "Installation complete."
echo "Please reboot."
echo
echo "Optional setup (if skipped above):"
echo
echo "  ~/.dotfiles/install/arch-container-setup.sh"
echo "  ~/.dotfiles/install/arch-nordvpn-setup.sh"
echo
echo "Machine-specific setup (only if needed):"
echo
echo "  ~/.dotfiles/install/arch-secure-boot-setup.sh"
echo "  ~/.dotfiles/install/arch-nvidia-setup.sh"
echo "  ~/.dotfiles/install/arch-printer-setup.sh"
echo "========================================"
