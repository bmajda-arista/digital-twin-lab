#!/usr/bin/env python3
"""Generate minimal startup configs for CVaaS onboarding."""

import os

TEMPLATE = """\
hostname {hostname}
!
no aaa root
!
username arista privilege 15 role network-admin secret arista
!
vrf instance MGMT
!
ip name-server vrf MGMT 8.8.8.8
dns domain digital.twin.lab
!
platform tfa
   personality arfa
!
ntp local-interface vrf MGMT Management1
ntp server vrf MGMT 0.pool.ntp.org
ntp server vrf MGMT 1.pool.ntp.org
ntp server vrf MGMT 2.pool.ntp.org
!
service routing protocols model multi-agent
!
management api http-commands
   protocol https
   no shutdown
   !
   vrf MGMT
      no shutdown
!
aaa authorization exec default local
!
interface Management1
   vrf MGMT
   ip address {mgmt_ip}/24
!
ip route vrf MGMT 0.0.0.0/0 172.16.2.1
!
daemon TerminAttr
   exec /usr/bin/TerminAttr -cvaddr=apiserver.arista.io:443 -cvauth=token-secure,/mnt/flash/cv-onboarding-token -cvvrf=MGMT -smashexcludes=ale,flexCounter,hardware,kni,pulse,strata -ingestexclude=/Sysdb/cell/1/agent,/Sysdb/cell/2/agent -taillogs
   no shutdown
!
end
"""

NODES = {
    "spine-1":      "172.16.2.11",
    "spine-2":      "172.16.2.12",
    "idf1-leaf-a":  "172.16.2.101",
    "idf1-leaf-b":  "172.16.2.102",
    "idf1-member":  "172.16.2.103",
    "idf2-leaf-a":  "172.16.2.111",
    "idf2-leaf-b":  "172.16.2.112",
    "idf2-member":  "172.16.2.113",
    "idf3-leaf-a":  "172.16.2.121",
    "idf3-leaf-b":  "172.16.2.122",
    "idf3-member":  "172.16.2.123",
    "idf4-leaf-a":  "172.16.2.131",
    "idf4-leaf-b":  "172.16.2.132",
    "idf4-member":  "172.16.2.133",
    "idf5-leaf-a":  "172.16.2.141",
    "idf5-leaf-b":  "172.16.2.142",
    "idf5-member":  "172.16.2.143",
    "idf6-leaf-a":  "172.16.2.151",
    "idf6-leaf-b":  "172.16.2.152",
    "idf6-member":  "172.16.2.153",
    "idf7-leaf-a":  "172.16.2.161",
    "idf7-leaf-b":  "172.16.2.162",
    "idf7-member":  "172.16.2.163",
    "dc-leaf-1":    "172.16.2.201",
    "dc-leaf-2":    "172.16.2.202",
    "dc-leaf-3":    "172.16.2.203",
    "dc-leaf-4":    "172.16.2.204",
    "dc-acc-1":     "172.16.2.211",
    "dc-acc-2":     "172.16.2.212",
}

outdir = os.path.join(os.path.dirname(__file__), "init-configs")
os.makedirs(outdir, exist_ok=True)

for hostname, ip in NODES.items():
    path = os.path.join(outdir, f"{hostname}.cfg")
    with open(path, "w") as f:
        f.write(TEMPLATE.format(hostname=hostname, mgmt_ip=ip))

print(f"Generated {len(NODES)} configs in {outdir}/")
