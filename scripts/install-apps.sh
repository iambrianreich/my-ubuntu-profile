#!/bin/sh

# Installs additional applications and developer tools found on this machine
# that aren't covered by the base packages in profile.sh.

# Per-user installs land here; it may not be on PATH until the next login.
PATH="$HOME/.local/bin:$PATH"
export PATH

BITWARDEN_SERVER_URL="https://vault.ccglabs.net"

if ! command -v curl > /dev/null 2>&1; then
    sudo apt update
    sudo apt install -y curl
fi

# --- APT repositories ---

curl -fsSL https://dl.google.com/linux/linux_signing_key.pub | sudo gpg --yes --dearmor -o /usr/share/keyrings/google-chrome.gpg
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome.gpg] http://dl.google.com/linux/chrome/deb/ stable main" | sudo tee /etc/apt/sources.list.d/google-chrome.list > /dev/null
sudo apt update
sudo apt install -y google-chrome-stable

# Force-install Bitwarden extension for Chrome, pointed at our self-hosted server
sudo mkdir -p /etc/opt/chrome/policies/managed
sudo tee /etc/opt/chrome/policies/managed/bitwarden.json > /dev/null <<EOF
{
    "ExtensionInstallForcelist": [
        "nngceckbapebfimnlniiiahkandclblb;https://clients2.google.com/service/update2/crx"
    ],
    "3rdparty": {
        "extensions": {
            "nngceckbapebfimnlniiiahkandclblb": {
                "environment": {
                    "base": "${BITWARDEN_SERVER_URL}"
                }
            }
        }
    }
}
EOF

# Node.js + npm from NodeSource (the nodejs package bundles npm)
if ! command -v node > /dev/null 2>&1 || ! command -v npm > /dev/null 2>&1; then
    curl -fsSL https://deb.nodesource.com/setup_24.x | sudo -E bash -
    sudo apt install -y nodejs
fi

# --- APT packages ---

sudo apt install -y \
    apache2 libapache2-mod-php \
    mysql-server \
    php php-cli php-mysql \
    composer \
    python3-pip pipenv \
    python3-dotenv python3-fastapi python3-httpx uvicorn \
    rclone \
    sqlite3 \
    vlc vlc-plugin-access-extra \
    obs-studio \
    openjdk-11-jre \
    glabels \
    alien \
    pcscd scdaemon \
    yubikey-manager yubikey-personalization \
    libpam-u2f

# YubiKey smart-card support (PIV/GPG) requires pcscd running
sudo systemctl enable --now pcscd

# --- Snaps ---

sudo snap install docker
sudo snap install firefox

# Force-install Bitwarden extension for Firefox, pointed at our self-hosted server
sudo mkdir -p /etc/firefox/policies
sudo tee /etc/firefox/policies/policies.json > /dev/null <<EOF
{
    "policies": {
        "ExtensionSettings": {
            "{446900e4-71c2-419f-a6a7-df9c091e268b}": {
                "install_url": "https://addons.mozilla.org/firefox/downloads/latest/bitwarden-password-manager/latest.xpi",
                "installation_mode": "force_installed"
            }
        },
        "3rdparty": {
            "Extensions": {
                "{446900e4-71c2-419f-a6a7-df9c091e268b}": {
                    "environment": {
                        "base": "${BITWARDEN_SERVER_URL}"
                    }
                }
            }
        }
    }
}
EOF
sudo snap install obsidian --classic
sudo snap install gimp
sudo snap install inkscape
sudo snap install libreoffice
sudo snap install zoom-client
sudo snap install mpv
sudo snap install freecad

# --- Tools installed via upstream install scripts ---

# No sudo: Claude Code installs to ~/.local/bin and updates itself. Check that
# path too, since it may not be on PATH until the next login.
if ! command -v claude > /dev/null 2>&1 && [ ! -x "$HOME/.local/bin/claude" ]; then
    curl -fsSL https://claude.ai/install.sh | bash
fi

# Same deal as Claude Code: per-user install to ~/.local/bin, no sudo.
if ! command -v herdr > /dev/null 2>&1 && [ ! -x "$HOME/.local/bin/herdr" ]; then
    curl -fsSL https://herdr.dev/install.sh | sh
fi

curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o /tmp/awscliv2.zip
unzip -o /tmp/awscliv2.zip -d /tmp
if command -v aws > /dev/null 2>&1; then
    sudo /tmp/aws/install --update
else
    sudo /tmp/aws/install
fi
rm -rf /tmp/awscliv2.zip /tmp/aws

# Native build, which needs no Java: the regular one requires Java 25. Run it
# rather than just look for it, to replace an install that can't find its Java.
if ! signal-cli --version > /dev/null 2>&1; then
    SIGNAL_CLI_VERSION=$(curl -fsSL https://api.github.com/repos/AsamK/signal-cli/releases/latest | grep -oP '"tag_name": "\K(.*)(?=")')
    SIGNAL_TMP=$(mktemp -d)
    if curl -fsSL "https://github.com/AsamK/signal-cli/releases/download/${SIGNAL_CLI_VERSION}/signal-cli-${SIGNAL_CLI_VERSION#v}-Linux-native.tar.gz" -o "$SIGNAL_TMP/signal-cli.tar.gz" \
        && tar xzf "$SIGNAL_TMP/signal-cli.tar.gz" -C "$SIGNAL_TMP" signal-cli; then
        # Remove first: an earlier install left a symlink into /opt here
        sudo rm -f /usr/local/bin/signal-cli
        sudo install -m 755 "$SIGNAL_TMP/signal-cli" /usr/local/bin/signal-cli
    fi
    rm -rf "$SIGNAL_TMP"
fi

# No sudo: that resets HOME to /root and silently installs to a different tree.
# If npm's global prefix isn't writable (NodeSource defaults to /usr), point it
# at ~/.local, which is saved in the user's ~/.npmrc.
# Claude Code is deliberately absent here -- it's installed natively above to
# ~/.local/bin, and the npm build would overwrite or shadow it.
if command -v npm > /dev/null 2>&1; then
    NPM_PREFIX=$(npm config get prefix)
    # A prefix the user chose may not exist yet; that doesn't make it unusable
    mkdir -p "$NPM_PREFIX" 2> /dev/null
    if [ ! -w "$NPM_PREFIX" ]; then
        if [ -s "${NVM_DIR:-$HOME/.nvm}/nvm.sh" ]; then
            # nvm refuses to work with a prefix in ~/.npmrc, so don't save it
            export npm_config_prefix="$HOME/.local"
        else
            npm config set prefix "$HOME/.local" --location=user
        fi
    fi
    # pi's old package name owns the same command, which makes the install fail
    npm uninstall -g @mariozechner/pi-coding-agent > /dev/null 2>&1
    npm install -g opencode-ai @earendil-works/pi-coding-agent \
        || echo "warning: global npm install failed" >&2
fi

# --- Report anything that didn't install ---

MISSING=""
for cmd in google-chrome node npm claude herdr aws signal-cli opencode pi; do
    command -v "$cmd" > /dev/null 2>&1 || MISSING="$MISSING $cmd"
done
if [ -n "$MISSING" ]; then
    echo "warning: not installed:$MISSING" >&2
fi
