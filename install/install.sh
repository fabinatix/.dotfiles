#!/usr/bin/env bash
# Generic Arch Linux bootstrap shared by every machine.
# Optional setup:
#   arch-container-setup.sh
#   arch-onedrive-setup.sh
#   arch-nordvpn-setup.sh
# Hardware- and host-specific steps:
#   arch-secure-boot-setup.sh
#   arch-nvidia-setup.sh
#   arch-printer-setup.sh
set -euo pipefail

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
cp -a "$HOME/.dotfiles/ssh/." "$HOME/.ssh"
echo "Decrypting private SSH key..."
for attempt in 1 2 3; do
  if age -d id_ed25519.age > id_ed25519; then
    break
  fi
  rm -f id_ed25519
  if [[ $attempt -eq 3 ]]; then
    echo "Failed to decrypt SSH key after 3 attempts." >&2
    exit 1
  fi
  echo "Wrong passphrase (attempt $attempt/3). Try again..."
done
chmod 600 "$HOME/.ssh/known_hosts"
chmod 600 "$HOME/.ssh/id_ed25519"
rm id_ed25519.age
echo "Testing GitHub SSH authentication..."
ssh -i ~/.ssh/id_ed25519 -T git@github.com || true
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
stow bashrc git fonts onedrive
fc-cache -fv
source "$HOME/.bashrc"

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
  read -r -p "Install optional components (container engines, OneDrive, NordVPN)? [y/N] " \
    install_optional_services
fi
if [[ "${install_optional_services}" =~ ^[Yy]$ ]]; then
  "$HOME/.dotfiles/install/arch-container-setup.sh"
  "$HOME/.dotfiles/install/arch-onedrive-setup.sh"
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
echo
echo "  ~/.dotfiles/install/arch-onedrive-setup.sh"
echo "  ~/.dotfiles/install/arch-nordvpn-setup.sh"
echo
echo "Machine-specific setup (only if needed):"
echo
echo "  ~/.dotfiles/install/arch-secure-boot-setup.sh"
echo "  ~/.dotfiles/install/arch-nvidia-setup.sh"
echo "  ~/.dotfiles/install/arch-printer-setup.sh"
echo "========================================"
