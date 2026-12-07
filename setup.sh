#!/usr/bin/env bash
set -euo pipefail

CEOS_IMAGE="ceos:4.37.0F"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

info()  { printf '\033[1;34m[INFO]\033[0m  %s\n' "$1"; }
ok()    { printf '\033[1;32m[OK]\033[0m    %s\n' "$1"; }
warn()  { printf '\033[1;33m[WARN]\033[0m  %s\n' "$1"; }
fail()  { printf '\033[1;31m[FAIL]\033[0m  %s\n' "$1"; exit 1; }

# ── 1. Docker ────────────────────────────────────────────────
info "Checking Docker..."
if ! command -v docker &>/dev/null; then
    fail "Docker is not installed. Install it first: https://docs.docker.com/engine/install/"
fi
if ! docker info &>/dev/null; then
    fail "Docker daemon is not running. Start it and re-run this script."
fi
ok "Docker is running"

# ── 2. cEOS image ───────────────────────────────────────────
info "Checking cEOS image ($CEOS_IMAGE)..."
if ! docker images --format '{{.Repository}}:{{.Tag}}' | grep -q "^${CEOS_IMAGE}$"; then
    fail "cEOS image '$CEOS_IMAGE' not found in Docker.
    Download it from https://www.arista.com/en/support/software-download (requires Arista account).
    Then import:  docker import cEOS64-lab-4.37.0F.tar.xz ceos:4.37.0F"
fi
ok "cEOS image found"

# ── 3. Containerlab ─────────────────────────────────────────
info "Checking Containerlab..."
if command -v clab &>/dev/null; then
    ok "Containerlab already installed ($(clab version 2>/dev/null | grep -oP 'version: \K\S+' || echo 'unknown'))"
else
    info "Installing Containerlab..."
    bash -c "$(curl -sL https://get.containerlab.dev)"
    ok "Containerlab installed"
fi

# ── 4. Node.js 24+ (for EOS MCP server) ────────────────────
info "Checking Node.js..."
NEED_NODE=false
if command -v node &>/dev/null; then
    NODE_MAJOR=$(node -v | grep -oP '(?<=v)\d+')
    if [ "$NODE_MAJOR" -ge 24 ]; then
        ok "Node.js $(node -v) already installed"
    else
        warn "Node.js $(node -v) found but v24+ is required for EOS MCP server"
        NEED_NODE=true
    fi
else
    NEED_NODE=true
fi

if [ "$NEED_NODE" = true ]; then
    info "Installing Node.js 24 via NodeSource..."
    curl -fsSL https://deb.nodesource.com/setup_24.x | sudo -E bash -
    sudo apt-get install -y nodejs
    ok "Node.js $(node -v) installed"
fi

# ── 5. CVaaS token ──────────────────────────────────────────
info "Checking CVaaS token..."
NEED_TOKEN=false

if [ -f "$SCRIPT_DIR/pilot/token" ] && [ -s "$SCRIPT_DIR/pilot/token" ] && \
   [ -f "$SCRIPT_DIR/full/token" ] && [ -s "$SCRIPT_DIR/full/token" ]; then
    ok "CVaaS tokens already in place"
else
    NEED_TOKEN=true
fi

if [ "$NEED_TOKEN" = true ]; then
    echo ""
    echo "┌─────────────────────────────────────────────────────────────┐"
    echo "│  CVaaS service account token required.                     │"
    echo "│  Generate it in CloudVision portal:                        │"
    echo "│  Settings > Service Accounts > Generate Token              │"
    echo "└─────────────────────────────────────────────────────────────┘"
    echo ""
    read -rp "Paste your CVaaS token: " CVAAS_TOKEN

    if [ -z "$CVAAS_TOKEN" ]; then
        fail "No token provided. Re-run setup.sh when you have your token."
    fi

    printf '%s' "$CVAAS_TOKEN" > "$SCRIPT_DIR/pilot/token"
    printf '%s' "$CVAAS_TOKEN" > "$SCRIPT_DIR/full/token"
    ok "Token saved to pilot/token and full/token"
fi

# ── Summary ─────────────────────────────────────────────────
echo ""
echo "┌─────────────────────────────────────────────────────────────┐"
echo "│  Setup complete!                                           │"
echo "│                                                            │"
echo "│  Deploy a lab:                                             │"
echo "│    Pilot (2 nodes):   sudo clab deploy -t pilot/topology.clab.yml  │"
echo "│    Full  (27 nodes):  sudo clab deploy -t full/topology.clab.yml   │"
echo "│                                                            │"
echo "│  Use with Claude Code:                                     │"
echo "│    export EOS_MCP_PASSWORD=admin                           │"
echo "│    claude                                                  │"
echo "└─────────────────────────────────────────────────────────────┘"
