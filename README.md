# Arista Digital Twin Lab

Containerlab-based digital twin of an Arista campus + data center network with CVaaS (CloudVision as-a-Service) integration.

## Topologies

| Lab | Nodes | Description |
|-----|-------|-------------|
| **single-pod-pilot** | 2 | MLAG spine pair — quick start, low resources |
| **single-pod-dc-campus** | 29 | Campus DC fabric — 2 spines, 7 IDFs, 4 DC leafs, 2 DC access switches |

## Requirements

- Linux host (Ubuntu recommended)
- Docker
- Arista cEOS image (`ceos:4.37.0F`) — download from [arista.com](https://www.arista.com/en/support/software-download)
- CVaaS service account token — generate in CloudVision portal: Settings > Service Accounts

## Quick Start

```bash
git clone --recurse-submodules https://github.com/bmajda-arista/digital-twin-lab.git
cd digital-twin-lab

# Import cEOS image (if not already in Docker)
docker import cEOS64-lab-4.37.0F.tar.xz ceos:4.37.0F

# Run setup (installs containerlab, Node.js, prompts for CVaaS token)
./setup.sh

# Deploy a lab
sudo clab deploy -t single-pod-pilot/topology.clab.yml       # 2 nodes
sudo clab deploy -t single-pod-dc-campus/topology.clab.yml  # 29 nodes
```

## Claude Code Integration

The repo includes an [EOS MCP server](https://github.com/aristanetworks/eos-mcp-server) configuration that lets Claude interact with running switches directly.

```bash
export EOS_MCP_PASSWORD=admin
claude
```

## Lab Management

```bash
# Inspect running lab
sudo clab inspect -t single-pod-pilot/topology.clab.yml

# SSH to a node
ssh admin@spine-1

# Save configs before destroying
sudo clab save -t single-pod-pilot/topology.clab.yml

# Destroy lab
sudo clab destroy -t single-pod-pilot/topology.clab.yml
```

## Project Structure

```
digital-twin-lab/
├── setup.sh                   # Bootstrap script
├── switch-interface-maps/     # Git submodule — Arista HW interface maps
├── single-pod-pilot/          # 2-node lab
│   ├── topology.clab.yml
│   ├── init-configs/          # Startup configs (CVaaS bootstrap + eAPI)
│   ├── inventory.yml          # EOS MCP server inventory
│   └── token.example          # CVaaS token placeholder
└── single-pod-dc-campus/      # 29-node lab
    ├── topology.clab.yml
    ├── init-configs/          # Startup configs (CVaaS bootstrap)
    ├── generate_configs.py    # Config generator script
    └── token.example          # CVaaS token placeholder
```
