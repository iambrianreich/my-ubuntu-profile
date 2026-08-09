#!/bin/sh

# Installs additional applications and developer tools found on this machine
# that aren't covered by the base packages in profile.sh.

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

if ! command -v signal-desktop > /dev/null 2>&1; then
    curl -fsSL https://updates.signal.org/desktop/apt/keys.asc -o /tmp/signal-desktop.asc
    sudo gpg --dearmor -o /usr/share/keyrings/signal-desktop-keyring.gpg /tmp/signal-desktop.asc
    rm -f /tmp/signal-desktop.asc
    echo "deb [arch=amd64 signed-by=/usr/share/keyrings/signal-desktop-keyring.gpg] https://updates.signal.org/desktop/apt xenial main" | sudo tee /etc/apt/sources.list.d/signal-xenial.list > /dev/null
    sudo apt update
    sudo apt install -y signal-desktop
fi

# Node.js + npm from NodeSource (the nodejs package bundles npm)
if ! command -v node > /dev/null 2>&1 || ! command -v npm > /dev/null 2>&1; then
    curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
    sudo apt install -y nodejs
fi

# --- APT packages ---

sudo apt install -y \
    apache2 libapache2-mod-php \
    mysql-server \
    php php-cli php-mysql \
    composer \
    python3-pip pipenv \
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
sudo snap install datagrip --classic
sudo snap install obsidian --classic
sudo snap install gimp
sudo snap install inkscape
sudo snap install libreoffice
sudo snap install keepassxc
sudo snap install remmina
sudo snap install telegram-desktop
sudo snap install zoom-client
sudo snap install mpv
sudo snap install freecad
sudo snap install fusion360 --edge --devmode
sudo snap install openra

# --- Tools installed via upstream install scripts ---

if ! command -v ollama > /dev/null 2>&1; then
    curl -fsSL https://ollama.com/install.sh | sh
fi

curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o /tmp/awscliv2.zip
unzip -o /tmp/awscliv2.zip -d /tmp
if command -v aws > /dev/null 2>&1; then
    sudo /tmp/aws/install --update
else
    sudo /tmp/aws/install
fi
rm -rf /tmp/awscliv2.zip /tmp/aws

if ! command -v workspacesclient > /dev/null 2>&1; then
    sudo apt install -y opensc-pkcs11
    curl -fsSL "https://d3nt0h4h6pmmc4.cloudfront.net/new_workspacesclient_noble_amd64.deb" -o /tmp/workspacesclient.deb
    # AWS ships this deb pinned to noble's libicu74/libxml2 package names; newer
    # Ubuntu renames those SONAME packages (e.g. libicu78, libxml2-16) but the
    # binary loads fine against them, so apt's version-pinned Depends is a false
    # negative -- force past it rather than via apt.
    sudo dpkg -i --force-depends /tmp/workspacesclient.deb
    rm -f /tmp/workspacesclient.deb
fi

if ! command -v signal-cli > /dev/null 2>&1; then
    SIGNAL_CLI_VERSION=$(curl -fsSL https://api.github.com/repos/AsamK/signal-cli/releases/latest | grep -oP '"tag_name": "\K(.*)(?=")')
    curl -fsSL "https://github.com/AsamK/signal-cli/releases/download/${SIGNAL_CLI_VERSION}/signal-cli-${SIGNAL_CLI_VERSION#v}.tar.gz" -o /tmp/signal-cli.tar.gz
    sudo tar xf /tmp/signal-cli.tar.gz -C /opt
    sudo ln -sf "/opt/signal-cli-${SIGNAL_CLI_VERSION#v}/bin/signal-cli" /usr/local/bin/signal-cli
    rm /tmp/signal-cli.tar.gz
fi

# No sudo: npm's prefix comes from the invoking user's ~/.npmrc. Running this
# under sudo resets HOME to /root and silently installs to a different tree.
# Claude Code is deliberately absent here -- it's installed natively to
# ~/.local/bin, and the npm build would shadow it from earlier in PATH.
if command -v npm > /dev/null 2>&1; then
    npm install -g opencode-ai @mariozechner/pi-coding-agent openclaw \
        || echo "warning: global npm install failed" >&2
fi

if command -v pip3 > /dev/null 2>&1; then
    pip3 install --user python-dotenv fastapi httpx uvicorn
fi
