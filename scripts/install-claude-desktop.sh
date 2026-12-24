#!/bin/sh

# Installs Claude Desktop (beta on Linux) from Anthropic's apt repository.
# Supports Ubuntu 22.04+ and Debian 12+ on amd64 and arm64. Safe to run again.
# Docs: https://code.claude.com/docs/en/desktop-linux
#
# Usage: install-claude-desktop.sh

set -e

KEY_URL="https://downloads.claude.ai/claude-desktop/key.asc"
KEY_FINGERPRINT="31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE"
KEYRING="/usr/share/keyrings/claude-desktop-archive-keyring.asc"
REPO_URL="https://downloads.claude.ai/claude-desktop/apt/stable"
SOURCES_LIST="/etc/apt/sources.list.d/claude-desktop.list"

ARCH=$(dpkg --print-architecture)
case "$ARCH" in
    amd64|arm64) ;;
    *)
        echo "error: Claude Desktop does not support the $ARCH architecture" >&2
        exit 1
        ;;
esac

if ! command -v curl > /dev/null 2>&1 || ! command -v gpg > /dev/null 2>&1; then
    # Another repository failing to refresh shouldn't block this install
    sudo apt update || echo "warning: apt update reported errors" >&2
    sudo apt install -y curl gnupg
fi

# Check the signing key before apt is told to trust it
KEY_TMP=$(mktemp)
trap 'rm -f "$KEY_TMP"' EXIT
curl -fsSL "$KEY_URL" -o "$KEY_TMP"
FOUND=$(gpg --show-keys --with-colons "$KEY_TMP" \
    | awk -F: '$1 == "pub" { want = 1 } $1 == "fpr" && want { print $10; want = 0 }')
if [ "$FOUND" != "$KEY_FINGERPRINT" ]; then
    echo "error: the Claude Desktop signing key has an unexpected fingerprint: $FOUND" >&2
    exit 1
fi
sudo install -m 644 "$KEY_TMP" "$KEYRING"

# Listing the repository twice makes apt warn, or fail for every package if the
# two entries name different keys. "apt modernize-sources" moves our entry to a
# .sources file, so ask apt what it already uses; this downloads nothing.
if [ ! -e "$SOURCES_LIST" ] \
    && apt-get --print-uris update | grep -F "'$REPO_URL/" > /dev/null; then
    echo "Claude Desktop repository already listed"
else
    echo "deb [arch=$ARCH signed-by=$KEYRING] $REPO_URL stable main" \
        | sudo tee "$SOURCES_LIST" > /dev/null
fi

sudo apt update || echo "warning: apt update reported errors" >&2
sudo apt install -y claude-desktop
