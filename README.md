# Arista Digital Twin Lab

Containerlab-based digital twin of an Arista campus + data center network with CVaaS (CloudVision as-a-Service) integration. Each switch runs as a cEOS container with hardware interface mappings, so EOS and CVaaS see the same port layout as a physical device.

## Topologies

| Lab | Nodes | Description | Resources |
|-----|-------|-------------|-----------|
| **single-pod-pilot** | 2 | MLAG spine pair (DCS-7050CX3-32C) — quick start | ~4 GB RAM |
| **single-pod-dc-campus** | 29 | Full campus DC fabric — 2 spines, 7 IDFs (3 switches each), 4 DC leafs, 2 DC access | ~58 GB RAM |
| **single-pod-poc** | 2 | Copy of pilot for ad-hoc PoC work — extend as needed | ~4 GB RAM |

### single-pod-dc-campus topology

```
                    ┌──────────┐  ┌──────────┐
                    │ spine-1  │──│ spine-2  │  MLAG peer-link
                    └────┬─────┘  └─────┬────┘
           ┌─────────────┼──────────────┼─────────────┐
     IDF-1..IDF-7        │              │        DC-leaf-1..4
   (leaf-a, leaf-b,      │              │        DC-acc-1..2
    member each)         │              │
```

**Switch models used:**

| Role | Model | Ports |
|------|-------|-------|
| Spine | DCS-7050CX3-32C | 34 (eth1–34) |
| IDF leaf/member | CCS-720XP-96ZC2 | 102 (eth1–102) |
| DC leaf | DCS-7050SX3-48YC8C | 56 (eth1–56) |
| DC access | CCS-720XP-96ZC2 | 102 (eth1–102) |

Unused ports are connected as dummy `host:` links so EOS reports the full port set.

## Requirements

- **Linux host** — Ubuntu 22.04+ recommended (bare-metal or VM; WSL2 works but needs Docker Desktop)
- **Docker** — running daemon (`docker info` should work)
- **Arista cEOS image** — `ceos:4.37.0F` imported into Docker (requires free Arista account)
- **CVaaS service account token** — for CloudVision onboarding (optional but recommended)
- **Node.js 24+** — only needed for Claude Code / EOS MCP server integration

## Quick Start

### 1. Clone the repo

```bash
git clone --recurse-submodules https://github.com/bmajda-arista/digital-twin-lab.git
cd digital-twin-lab
```

> `--recurse-submodules` pulls the `switch-interface-maps` submodule (Arista hardware interface mapping JSONs). If you forgot it, run: `git submodule update --init`

### 2. Import the cEOS image

Download `cEOS64-lab-4.37.0F.tar.xz` from [arista.com/support/software-download](https://www.arista.com/en/support/software-download) (free account required, look for **cEOS-lab** under EOS downloads), then:

```bash
docker import cEOS64-lab-4.37.0F.tar.xz ceos:4.37.0F
```

Verify it's there:

```bash
docker images | grep ceos
```

### 3. Run setup

```bash
./setup.sh
```

The script will:
1. Install Containerlab (and Docker if missing)
2. Verify the cEOS image exists
3. Install Node.js 24 (for EOS MCP server)
4. Prompt for your CVaaS token and save it to each lab's `token` file

### 4. Deploy a lab

```bash
# Pilot — 2-node spine pair, good for first run
sudo clab deploy -t single-pod-pilot/topology.clab.yml

# DC Campus — full 29-node fabric
sudo clab deploy -t single-pod-dc-campus/topology.clab.yml

# PoC — 2-node starting point for experiments
sudo clab deploy -t single-pod-poc/topology.clab.yml
```

> You can run multiple labs simultaneously — each uses a separate management network (172.16.2.0/24, 172.16.3.0/24, 172.16.4.0/24).

## CVaaS Onboarding

Each switch boots with TerminAttr configured to connect to CVaaS. For this to work:

### Generating the token

1. Log into your CVaaS portal (e.g. `www.arista.io`)
2. Go to **Settings > Service Accounts**
3. Create a service account (or use an existing one)
4. Click **Generate Token** — copy the full token string

### Saving the token

The `setup.sh` script prompts for it, but you can also do it manually:

```bash
# Paste token into each lab that needs CVaaS
echo -n "YOUR_TOKEN_HERE" > single-pod-pilot/token
echo -n "YOUR_TOKEN_HERE" > single-pod-dc-campus/token
echo -n "YOUR_TOKEN_HERE" > single-pod-poc/token
```

The `token` file is bind-mounted into each container at `/mnt/flash/cv-onboarding-token` and is excluded from git.

### How onboarding works

Each switch's startup config includes a TerminAttr daemon that:
- Connects to `apiserver.arista.io:443` using the token
- Streams telemetry and state via the MGMT VRF
- Registers the device in your CVaaS inventory automatically

After deploying, switches should appear in CVaaS within 1–2 minutes. If they don't:

```bash
# SSH into a switch and check TerminAttr
ssh admin@spine-1
show daemon TerminAttr
show management api http-commands
```

Common issues:
- **Token expired/invalid** — regenerate in CVaaS and update the `token` file, then redeploy with `--reconfigure`
- **DNS not resolving** — check `ip name-server vrf MGMT` in the config
- **No route to internet** — the MGMT VRF needs a default route via the containerlab bridge (`172.16.X.1`)

## Interface Mappings

The `switch-interface-maps` submodule (from [aristanetworks/switch-interface-maps](https://github.com/aristanetworks/switch-interface-maps)) provides `EosIntfMapping.json` files that tell cEOS how to map container `ethN` interfaces to real hardware names (e.g. `Ethernet1/1`, `Ethernet49/1`).

Each node's topology definition binds the appropriate mapping file:

```yaml
binds:
  - ../switch-interface-maps/Datacenter/DCS-7050CX3-32C_EosIntfMapping.json:/mnt/flash/EosIntfMapping.json:ro
```

This means `show interfaces` in EOS displays real hardware names instead of generic `Ethernet1`, `Ethernet2`, etc.

## Lab Management

### Connecting to switches

```bash
# SSH (default user: admin, no password for pilot; arista/arista for dc-campus)
ssh admin@spine-1

# Or via docker exec
docker exec -it spine-1 Cli
```

### Inspect, save, destroy

```bash
# See all running labs
sudo clab inspect -a

# Inspect a specific lab
sudo clab inspect -t single-pod-pilot/topology.clab.yml

# Save running configs to init-configs/ (preserves changes across restarts)
sudo clab save -t single-pod-pilot/topology.clab.yml

# Destroy a lab (removes containers and links)
sudo clab destroy -t single-pod-pilot/topology.clab.yml

# Redeploy with fresh startup configs (wipes running config)
sudo clab deploy -t single-pod-pilot/topology.clab.yml --reconfigure
```

### Management IPs

Each lab uses a dedicated management subnet:

| Lab | Subnet | Gateway |
|-----|--------|---------|
| single-pod-dc-campus | 172.16.2.0/24 | 172.16.2.1 |
| single-pod-pilot | 172.16.3.0/24 | 172.16.3.1 |
| single-pod-poc | 172.16.4.0/24 | 172.16.4.1 |

Individual node IPs are defined in `topology.clab.yml` under `mgmt-ipv4`.

## Claude Code Integration

The repo includes an [EOS MCP server](https://github.com/aristanetworks/eos-mcp-server) configuration (`.claude/settings.json`) that lets Claude Code interact with running switches directly — show commands, config changes, troubleshooting.

```bash
# Set the eAPI password, then start Claude Code
export EOS_MCP_PASSWORD=admin
claude
```

The MCP server uses the inventory file at `single-pod-pilot/inventory.yml`. To use it with a different lab, update the path in `.claude/settings.json`.

## Project Structure

```
digital-twin-lab/
├── setup.sh                        # Bootstrap: containerlab, Docker, Node.js, CVaaS token
├── .gitignore                      # Excludes clab-*/ runtime dirs, token files, local settings
├── switch-interface-maps/          # Git submodule — Arista HW interface mapping JSONs
│
├── single-pod-pilot/               # 2-node lab (MLAG spine pair)
│   ├── topology.clab.yml           # Containerlab topology definition
│   ├── init-configs/               # EOS startup configs (TerminAttr + eAPI + MGMT)
│   │   ├── spine-1.cfg
│   │   └── spine-2.cfg
│   ├── interface_mapping.json      # Default fallback interface map
│   ├── inventory.yml               # EOS MCP server inventory
│   ├── token                       # CVaaS token (gitignored, created by setup.sh)
│   └── token.example               # Placeholder with instructions
│
├── single-pod-dc-campus/           # 29-node lab (full campus + DC fabric)
│   ├── topology.clab.yml           # Topology with all nodes + dummy interfaces
│   ├── init-configs/               # Startup configs for all 29 switches
│   ├── generate_configs.py         # Script to regenerate init-configs
│   ├── interface_mapping.json      # Default fallback interface map
│   ├── token                       # CVaaS token (gitignored)
│   └── token.example
│
└── single-pod-poc/                 # 2-node lab (PoC sandbox, based on pilot)
    ├── topology.clab.yml
    ├── init-configs/
    ├── interface_mapping.json
    ├── inventory.yml
    ├── token                       # CVaaS token (gitignored)
    └── token.example
```

## Troubleshooting

### "cEOS image not found"

```bash
# Check if the image is imported
docker images | grep ceos

# If missing, import it
docker import cEOS64-lab-4.37.0F.tar.xz ceos:4.37.0F
```

### Switches not appearing in CVaaS

1. Check if the `token` file exists and is non-empty in the lab directory
2. SSH into the switch and verify TerminAttr: `show daemon TerminAttr`
3. Check connectivity: `ping vrf MGMT apiserver.arista.io`
4. Redeploy with fresh configs: `sudo clab deploy -t <topology> --reconfigure`

### "Cannot create container — insufficient memory"

The dc-campus lab needs ~58 GB RAM (29 nodes × ~2 GB each). Use `single-pod-pilot` or `single-pod-poc` on smaller machines.

### Submodule not cloned

```bash
# If switch-interface-maps/ is empty
git submodule update --init
```

### Lab won't deploy — port conflicts

If a previous lab wasn't properly destroyed:

```bash
# List all containerlab-managed containers
sudo clab inspect -a

# Destroy everything
sudo clab destroy -a
```
