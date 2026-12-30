# .dotfiles

This is my public .dotfiles repository with configurations for Hyprland, Kitty
and more.

## Setup

This repo is optimized for use with [GNU stow](https://www.gnu.org/software/stow/):

```bash
cd .dotfiles

# Stow a single config
stow hypr

# Stow multiple configs
stow hypr kitty starship
```

## Personal Settings

Private configurations are kept in a separate private repository called
`.dotfiles-personal`, which is included here as a Git submodule. After cloning
this repository, initialize the submodule with:

```bash
cd .dotfiles
git submodule update --init private
```

You can update the submodule like this:

```bash
cd .dotfiles
git submodule update --remote private
git add private
git commit -m "Update private submodule"
git push
```

> [!note]
> The .dotfiles repo stores the exact commit hash of .dotfiles-personal in its Git
> history. If you make changes to the `main` branch of .dotfiles-personal, they
> are not automatically reflected here. You’ll need to manually update the
> submodule to get the latest state of the main branch.

## Installation

The `install/` directory contains scripts for setting up a fresh Arch Linux
system. See the [installation and VM testing guide](./install/README.md) for
the complete instructions.
