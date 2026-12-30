# Installation and VM testing

The [`install.sh`](./install.sh) script sets up my computer after a fresh
`archinstall`. It is recommended to test it in a virtual machine after every
change.

## Install in just 3 commands

Boot the Arch Linux installation medium, connect to the network, and run:

```bash
archinstall --config-url https://raw.githubusercontent.com/fabinatix/.dotfiles/main/install/user_configuration.json
```

Complete the setup, especially disk configuration and authentication, then
start the installation. After booting into the newly installed system, run:

```bash
git clone https://github.com/fabinatix/.dotfiles.git
./.dotfiles/install/install.sh
```

## One-time VM setup

1. Install Virtual Machine Manager and its dependencies:

   ```bash
   sudo pacman -Syu --needed \
       virt-manager \
       qemu-desktop \
       libvirt \
       dnsmasq \
       edk2-ovmf \
       libosinfo
   ```

2. Enable the required sockets:

   ```bash
   sudo systemctl enable --now \
       virtqemud.socket \
       virtnetworkd.socket \
       virtstoraged.socket
   systemctl is-active virtqemud.socket virtnetworkd.socket virtstoraged.socket
   ```

3. Allow your user to manage VMs, then reboot and verify the group membership:

   ```bash
   sudo usermod -aG libvirt "$USER"
   sudo reboot
   ```

   After reboot:

   ```bash
   groups
   ```

4. Enable the default virtual network and verify the libvirt connection:

   ```bash
   sudo virsh -c qemu:///system net-start default
   sudo virsh -c qemu:///system net-autostart default
   sudo virsh -c qemu:///system net-list --all
   virsh -c qemu:///system list --all
   ```

5. Download the latest Arch Linux ISO from the
   [Arch Linux download page](https://archlinux.org/download/#download-mirrors).
6. Start `virt-manager` and create a new VM:
   1. Select **Local install media (ISO image)** and choose the Arch Linux ISO.
   2. Allocate 4096 MiB of memory and 4 CPUs.
   3. Allocate 40 GiB of storage and finish creating the VM.
7. Start the VM, open its console, connect to the network, and run:

   ```bash
   archinstall --config-url https://raw.githubusercontent.com/fabinatix/.dotfiles/main/install/user_configuration.json
   ```

8. Complete the setup, especially disk configuration and authentication, and
   start the installation.
9. When installation is complete, shut down the VM and create a snapshot:
   1. Open **Manage VM snapshots** and click **+**.
   2. Set the name to `archinstall-base`.
   3. Set the status to **Shutoff** and the snapshot mode to **Internal**.

## Testing `install.sh`

Before every test run:

1. Open the Arch Linux VM.
2. Open **Manage VM snapshots**.
3. Right-click the `archinstall-base` snapshot and select **Start snapshot**.
4. Start the VM and log in.
5. Clone the dotfiles repository and run the installer:

   ```bash
   git clone https://github.com/fabinatix/.dotfiles.git
   ./.dotfiles/install/install.sh
   ```
