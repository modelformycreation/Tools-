# 1. Network Recon & Port Scanning

The first phase of any engagement: find live hosts, open ports, services and versions.
Everything here is installed by `install.sh` (categories: `network`, plus `base`).

## Core tools

### Nmap `[CORE]`
**The** standard port scanner. TCP/UDP scans, OS & version detection, and the NSE scripting engine (600+ scripts).

```bash
nmap -sV -sC -p- 10.10.10.10              # all ports, versions, default scripts
nmap -sU --top-ports 100 target           # top UDP ports
nmap --script vuln target                 # vulnerability scripts
nmap -sn 10.0.0.0/24                      # ping sweep (host discovery)
nmap -sS -T4 -oA scan target              # SYN scan, save all output formats
```
*Install:* apt `nmap` (includes `nping`).

### Masscan `[CORE]`
Asynchronous scanner built for raw speed — internet-wide scans at 10k+ packets/sec. Less detail than Nmap; use it to find ports fast, then point Nmap at the hits.

```bash
masscan 10.0.0.0/8 -p0-65535 --rate 10000
masscan target -p 80,443,8080 --rate 1000 -oJ results.json
```
*Install:* apt `masscan`. Needs root/CAP_NET_RAW.

### RustScan `[CORE]`
Scans all 65k ports in seconds (ulimit-tuned batch scanning), then automatically pipes the open ports into Nmap for detailed scanning.

```bash
rustscan -a target -- -sV -sC      # scan fast, hand off to nmap
rustscan -a target -b 10000 -t 2000
```
*Install:* GitHub release `.deb` → dpkg.

### Naabu `[CORE]`
ProjectDiscovery's fast port scanner written in Go; pairs perfectly with `httpx` and `nuclei` in pipelines.

```bash
naabu -host target.com -top-ports 1000
echo target.com | naabu -p - | httpx -silent
naabu -list hosts.txt -rate 3000 -o ports.txt
```
*Install:* `go install`.

### hping3 `[CORE]`
Packet-crafting swiss knife: custom TCP/UDP/ICMP packets, firewall testing, manual SYN floods (authorized testing only), OS fingerprinting, traceroute modes.

```bash
hping3 -S -p 80 -c 3 target          # SYN probes
hping3 --traceroute -V target
hping3 -1 target                     # ICMP mode
```
*Install:* apt `hping3`. Companion: `nping` ships with Nmap.

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **Zmap** | Internet-wide single-port scanning | apt `zmap`; use with `zgrab2` for banners |
| **Unicornscan** | Fast asynchronous TCP/UDP scanner | Kali package; great with `-mU` UDP mode |
| **arp-scan** | ARP discovery for LAN hosts | `arp-scan -l` — instant LAN inventory |
| **netdiscover** | Passive/active ARP discovery | `netdiscover -i eth0 -r 10.0.0.0/24` |
| **fping** | Bulk ping sweeps | `fping -a -g 10.0.0.0/24` |
| **nbtscan** | NetBIOS host discovery | `nbtscan -r 10.0.0.0/24` |
| **p0f** | Passive OS fingerprinting | Fingerprint hosts from their traffic, zero packets sent |
| **xprobe2** | Active OS fingerprinting | Older but still handy when Nmap OS guess fails |
| **angryip / Advanced IP Scanner** | GUI quick LAN scans | Desktop convenience tools |
| **nping** | Nmap's packet crafting companion | `nping --tcp -p 443 -c 2 target` |

## Typical workflow

```bash
# 1. find hosts
arp-scan -l                                    # LAN
nmap -sn 10.0.0.0/24                           # larger ranges

# 2. fast full port scan
masscan target -p0-65535 --rate 5000 -oL ports.txt
# or: rustscan -a target

# 3. detailed scan of the open ports
nmap -sV -sC -p $(cat ports.txt | awk '{print $3}' | paste -sd,) target

# 4. web ports → httpx
nmap -sV target | grep http    # then feed URLs into httpx / nuclei
```
