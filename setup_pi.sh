#!/usr/bin/env bash
# setup_pi.sh — Install PixelPod system dependencies on Raspberry Pi (Raspberry Pi OS / Debian)
# Run once as a user with sudo privileges:  bash setup_pi.sh

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[setup]${NC} $*"; }
warn()  { echo -e "${YELLOW}[warn]${NC}  $*"; }

# ── 1. System packages ────────────────────────────────────────────────────────

info "Updating package index..."
sudo apt-get update -q

info "Installing system packages..."
sudo apt-get install -y \
    libgpod-dev \
    python3-gpod \
    libchromaprint-tools \
    ffmpeg \
    python3-pip \
    python3-venv \
    curl \
    git

# ── 2. uv (Python package manager) ───────────────────────────────────────────

if ! command -v uv &>/dev/null; then
    info "Installing uv..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"
else
    info "uv already installed: $(uv --version)"
fi

# ── 3. librespot (Spotify audio streaming for fingerprint reference) ──────────

if ! command -v librespot &>/dev/null; then
    info "Installing librespot..."
    if command -v cargo &>/dev/null; then
        cargo install librespot
    else
        warn "cargo not found — installing Rust toolchain first..."
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
        source "$HOME/.cargo/env"
        cargo install librespot
    fi
else
    info "librespot already installed: $(librespot --version 2>&1 | head -1)"
fi

# ── 4. yt-dlp ─────────────────────────────────────────────────────────────────

if ! command -v yt-dlp &>/dev/null; then
    info "Installing yt-dlp..."
    sudo curl -L https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp \
        -o /usr/local/bin/yt-dlp
    sudo chmod a+rx /usr/local/bin/yt-dlp
else
    info "yt-dlp already installed: $(yt-dlp --version)"
    info "Updating yt-dlp..."
    sudo yt-dlp -U
fi

# ── 5. spotdl ─────────────────────────────────────────────────────────────────

if ! command -v spotdl &>/dev/null; then
    info "Installing spotdl..."
    # Install into user site-packages so it's available system-wide
    pip3 install --user spotdl
    export PATH="$HOME/.local/bin:$PATH"
else
    info "spotdl already installed: $(spotdl --version)"
fi

# ── 6. Python virtual environment + backend deps ─────────────────────────────

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVER_DIR="$SCRIPT_DIR/server"

if [[ -d "$SERVER_DIR" ]]; then
    info "Setting up Python virtual environment in server/..."
    cd "$SERVER_DIR"
    uv sync --group dev
    info "Python deps installed."
else
    warn "server/ directory not found at $SERVER_DIR — skipping Python deps."
fi

# ── 7. Data directory skeleton ────────────────────────────────────────────────

DATA_DIR="${SERVER_DIR:-/opt/pixelpod/server}/data"
info "Creating data directory at $DATA_DIR..."
mkdir -p "$DATA_DIR"

if [[ ! -f "$DATA_DIR/linked_playlists.json" ]]; then
    echo "[]" > "$DATA_DIR/linked_playlists.json"
fi

# Remind the user about secrets
warn "Gitignored credential files — create these manually if needed:"
warn "  $DATA_DIR/spotify_tokens.json  — written automatically after Spotify OAuth"
warn "  $DATA_DIR/youtube_cookies.txt  — export from Chrome/Firefox logged into YouTube Premium"

# ── 8. Done ───────────────────────────────────────────────────────────────────

echo
info "Setup complete. Next steps:"
echo "  1. Set environment variables in server/.env (or export them):"
echo "       LIBRARY_PATH=/path/to/your/music"
echo "       DATA_PATH=$DATA_DIR"
echo "       SPOTIFY_CLIENT_ID=..."
echo "       SPOTIFY_CLIENT_SECRET=..."
echo "       SPOTIFY_REDIRECT_URI=http://<pi-ip>:8000/auth/spotify/callback"
echo "  2. Start the server:"
echo "       cd server && uv run uvicorn main:app --host 0.0.0.0 --port 8000"
echo "  3. (Optional) Add to /etc/rc.local or a systemd unit for autostart."
