#!/bin/sh

# This script provisions my preferred applications, configuration, and settings on Ubuntu.
# Author: Brian Reich
# Created: May 14, 2024

# Refresh package lists and install the tools this script itself relies on
sudo apt update
sudo apt install -y curl unzip fontconfig rsync openssh-client

# Work from a copy of this repo's files: the sync below can overwrite this
# checkout with an older one if the source home directory also contains it.
REPO_COPY=$(mktemp -d) || exit 1
trap 'rm -rf "$REPO_COPY"' EXIT
cp -R "$(dirname "$0")/.config" "$(dirname "$0")/scripts" "$REPO_COPY/" || exit 1

# Optionally sync a user profile from another server. This runs before the
# setup steps so that the configuration in this repo wins over synced files.
printf "Sync a user profile from another server? [y/N] "
read -r SYNC_PROFILE
case "$SYNC_PROFILE" in
    [Yy]*)
        printf "Source user: "
        read -r SOURCE_USER
        printf "Source server: "
        read -r SOURCE_SERVER
        printf "Destination user [%s]: " "$(whoami)"
        read -r DEST_USER
        DEST_USER="${DEST_USER:-$(whoami)}"
        sh "$REPO_COPY/scripts/sync-profile.sh" \
            --source-user "$SOURCE_USER" \
            --source-server "$SOURCE_SERVER" \
            --dest-user "$DEST_USER" || {
            echo "error: profile sync failed; stopping before setup" >&2
            exit 1
        }
        ;;
esac

if command -v git > /dev/null 2>&1; then
    echo "git installed"
else
    sudo apt install -y git
fi

if command -v gh > /dev/null 2>&1; then
    echo "gh installed"
else
    sudo apt install -y gh
fi

if command -v nvim > /dev/null 2>&1; then
    echo "neovim installed"
else
    sudo apt install -y neovim
fi

if command -v vim > /dev/null 2>&1; then
    echo "vim installed"
else
    sudo apt install -y vim
fi

sudo apt install -y tmux
sudo apt install -y alacritty

# Install VSCode
sudo snap install code --classic

# Install FiraCode Nerd Font
FONT_DIR="$HOME/.local/share/fonts/FiraCodeNerdFont"
# Look for the fonts themselves: a failed install can leave an empty directory
if ls "$FONT_DIR"/*.ttf > /dev/null 2>&1; then
    echo "FiraCode Nerd Font installed"
else
    echo "Installing FiraCode Nerd Font..."
    FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/FiraCode.zip"
    FONT_TMP=$(mktemp -d)
    if curl -fsSL "$FONT_URL" -o "$FONT_TMP/FiraCode.zip" \
        && unzip -q "$FONT_TMP/FiraCode.zip" -d "$FONT_TMP/fonts"; then
        mkdir -p "$FONT_DIR"
        cp "$FONT_TMP"/fonts/* "$FONT_DIR/"
        fc-cache -f
    else
        echo "warning: FiraCode Nerd Font install failed" >&2
    fi
    rm -rf "$FONT_TMP"
fi

# Install Ghostty
sudo snap install ghostty --classic
mkdir -p ~/.config/ghostty
cp "$REPO_COPY/.config/ghostty/config" ~/.config/ghostty/config

# Install Starship prompt. Upstream installer, since Ubuntu 24.04 has no apt
# package; it installs to /usr/local/bin and calls sudo itself.
if command -v starship > /dev/null 2>&1; then
    echo "starship installed"
else
    curl -fsSL https://starship.rs/install.sh | sh -s -- --yes
fi

# Configure Starship with Catppuccin Frappe theme
mkdir -p ~/.config
cp "$REPO_COPY/.config/starship.toml" ~/.config/starship.toml

# Add starship init to .bashrc if it installed and isn't already present
if command -v starship > /dev/null 2>&1 && ! grep -q 'eval "$(starship init bash)"' ~/.bashrc; then
    echo '' >> ~/.bashrc
    echo '# Initialize Starship prompt' >> ~/.bashrc
    echo 'eval "$(starship init bash)"' >> ~/.bashrc
fi

sudo apt install -y rpi-imager

# Install additional applications and developer tools
sh "$REPO_COPY/scripts/install-apps.sh"

# Install Claude Desktop
sh "$REPO_COPY/scripts/install-claude-desktop.sh" \
    || echo "warning: Claude Desktop install failed" >&2

# Install and enable the SSH server, opened on the firewall
sh "$REPO_COPY/scripts/install-ssh-server.sh"
