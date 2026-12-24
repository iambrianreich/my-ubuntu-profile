# my-ubuntu-profile

Shell scripts and config files for provisioning my preferred Ubuntu development environment.

## Usage

```bash
./profile.sh
```

Requires sudo privileges. Installs packages via `apt` and `snap`, and copies config files into `~/.config`. At the start it offers to sync a full user profile from another server onto this machine.

## What it installs

**`profile.sh`**
- git, gh, neovim, vim, tmux, alacritty
- VSCode (snap), Ghostty (snap) + its config
- FiraCode Nerd Font
- Starship prompt (Catppuccin Frappe theme) + `.bashrc` init
- rpi-imager

**`scripts/install-apps.sh`** (called automatically by `profile.sh`)
- apt: Google Chrome, Node.js (NodeSource), Apache/PHP/MySQL stack, Composer, Python (pip/pipenv, dotenv, FastAPI, HTTPX, Uvicorn), rclone, sqlite3, VLC, OBS Studio, OpenJDK 11, glabels, alien
- snap: Docker, Firefox, Obsidian, GIMP, Inkscape, LibreOffice, Zoom, mpv, FreeCAD
- upstream install scripts: Claude Code, herdr, AWS CLI v2
- global npm tool installs (into `~/.local` if npm's default location needs root)
- Bitwarden browser extension force-installed via Chrome/Firefox enterprise policy

**`scripts/install-claude-desktop.sh`** (called automatically by `profile.sh`)
- Claude Desktop (beta), from Anthropic's apt repository. Needs Ubuntu 22.04 or later, or Debian 12 or later.

To install only Claude Desktop, run:

```bash
./scripts/install-claude-desktop.sh
```

To remove Claude Desktop, also delete its repository entry. If you leave the entry, `apt update` can fail:

```bash
sudo apt purge claude-desktop
sudo rm -f /etc/apt/sources.list.d/claude-desktop.list /etc/apt/sources.list.d/claude-desktop.sources
```

## Profile sync

Before installing anything else, `profile.sh` will ask if you want to sync a user's full home directory from another server onto this machine (owner/permissions preserved). You'll be prompted for the source user, source server, and destination user (defaults to the current user).

Can also be run directly:

```bash
./scripts/sync-profile.sh --source-user USER --source-server HOST [--dest-user USER]
```

Requires SSH access from this machine to the source server, and sudo on this machine. SSH uses your own keys and config. Files that can't be read on the source are skipped with a warning, and synced files are owned by the destination user.

## Repository structure

- `profile.sh` — main provisioning script
- `scripts/install-apps.sh` — additional application/tool installs
- `scripts/install-claude-desktop.sh` — Claude Desktop install
- `scripts/sync-profile.sh` — remote home directory sync
- `.config/` — config files copied to `~/.config` (Ghostty, Starship)
