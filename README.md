# Arsenal — Pentest Toolkit Repo

A complete offensive-security toolkit in one repository:

- **`install.sh`** — one bash script that installs **~160 tools** on **Linux and WSL** (Debian/Ubuntu/Kali). Run it once, reboot your shell, and the box is ready for a pentest.
- **`docs/`** — a detailed reference for **every tool**: what it does, when to use it, key commands, and how it gets installed.

> ⚠️ **Legal**: only ever use these tools against systems you own or have explicit written authorization to test. Unauthorized access to computer systems is illegal in most jurisdictions.

---

## Quick start

```bash
git clone https://github.com/modelformycreation/Tools-.git arsenal
cd arsenal
sudo bash install.sh            # installs everything (takes a while, idempotent)
exec bash                       # or open a new shell
nmap --version && ffuf -V       # verify
```

Useful variants:

```bash
bash install.sh --list                    # show all categories
sudo bash install.sh -c base,network,dns,subdomains,webcontent,webvuln
sudo bash install.sh --no-update          # skip apt update/upgrade
sudo bash install.sh --tools-dir /opt/pentest
```

### What the installer does

1. Detects your environment (distro, package manager, **WSL vs native Linux**).
2. Installs base packages (compilers, python/go/node/ruby, build libs, wordlist dirs).
3. Installs tools per category using **apt, go install, pipx, Ruby gems, GitHub releases and source builds** — whichever is correct for each tool.
4. Links everything into `~/.local/bin` (added to your `PATH` via `~/.bashrc`).
5. Prints a full report of successes/failures. Re-running the script repairs anything that failed.

Layout after install:

| Location | Contents |
|---|---|
| `~/pentest-tools/` | Git-cloned tools, Windows collectors (`windows/`), Ghidra, Burp jar |
| `~/.local/bin/` | Launchers for Go/pip/release binaries |
| `/usr/share/wordlists/` | rockyou + distro wordlists |
| `~/pentest-tools/seclists/` | SecLists mirror |
| `~/pentest-tools/payloads-all-the-things/` | PayloadsAllTheThings mirror |

### WSL notes

- The script detects WSL automatically and installs everything the same way.
- Wi-Fi monitor mode and raw Layer-2 attacks are limited under WSL unless you pass a USB Wi-Fi adapter through with `usbipd-win`.
- Everything else (network recon, web, AD, cracking, reversing, cloud…) works identically to native Linux.

---

## Categories & documentation

| # | Category | Doc | Highlights |
|---|---|---|---|
| 1 | Network Recon & Port Scanning | [docs/01-network-recon.md](docs/01-network-recon.md) | nmap, masscan, rustscan, naabu, hping3 |
| 2 | DNS Enumeration | [docs/02-dns-enum.md](docs/02-dns-enum.md) | dnsrecon, dnsenum, dnsx, massdns, whois |
| 3 | Subdomain Enumeration | [docs/03-subdomain-enum.md](docs/03-subdomain-enum.md) | subfinder, amass, findomain, crt.sh |
| 4 | OSINT & Passive Recon | [docs/04-osint.md](docs/04-osint.md) | theHarvester, recon-ng, SpiderFoot, Shodan |
| 5 | Historical Data & Archive Mining | [docs/05-archive.md](docs/05-archive.md) | waybackurls, gau, waymore, katana |
| 6 | Web Content Discovery & Fuzzing | [docs/06-web-content.md](docs/06-web-content.md) | ffuf, gobuster, feroxbuster, Arjun, httpx |
| 7 | Web Vulnerability Scanning | [docs/07-web-vuln-scanning.md](docs/07-web-vuln-scanning.md) | nuclei, Nikto, OWASP ZAP, wpscan |
| 8 | Web Exploitation | [docs/08-web-exploit.md](docs/08-web-exploit.md) | sqlmap, XSStrike, commix, jwt_tool, BeEF |
| 9 | Proxy / Interception | [docs/09-proxy.md](docs/09-proxy.md) | Burp Suite, ZAP, mitmproxy, Caido |
| 10 | JavaScript / Client-Side Analysis | [docs/10-js-analysis.md](docs/10-js-analysis.md) | LinkFinder, SecretFinder, subjs |
| 11 | Network Attacks & MITM | [docs/11-network-attacks.md](docs/11-network-attacks.md) | Wireshark, bettercap, Responder, mitm6, Impacket |
| 12 | Password Attacks & Cracking | [docs/12-password-attacks.md](docs/12-password-attacks.md) | Hydra, John, Hashcat, CeWL, mimikatz |
| 13 | Active Directory / Windows | [docs/13-active-directory.md](docs/13-active-directory.md) | BloodHound, Rubeus, kerbrute, evil-winrm, NetExec |
| 14 | Privilege Escalation | [docs/14-privesc.md](docs/14-privesc.md) | LinPEAS, WinPEAS, pspy, Seatbelt, PowerUp |
| 15 | Exploitation Frameworks & C2 | [docs/15-frameworks-c2.md](docs/15-frameworks-c2.md) | Metasploit, Empire, Sliver, Havoc |
| 16 | Payload Generation & Evasion | [docs/16-payloads.md](docs/16-payloads.md) | msfvenom, Veil, Donut, ScareCrow |
| 17 | Tunneling & Pivoting | [docs/17-tunneling.md](docs/17-tunneling.md) | proxychains, chisel, ligolo-ng, sshuttle |
| 18 | Wireless | [docs/18-wireless.md](docs/18-wireless.md) | Aircrack-ng, Wifite2, Kismet, Wifiphisher |
| 19 | Reverse Engineering & Binary Exploitation | [docs/19-reversing.md](docs/19-reversing.md) | Ghidra, radare2, GDB+pwndbg, pwntools |
| 20 | Mobile | [docs/20-mobile.md](docs/20-mobile.md) | MobSF, Frida, objection, apktool, jadx |
| 21 | Cloud & Containers | [docs/21-cloud.md](docs/21-cloud.md) | Prowler, ScoutSuite, Pacu, trivy |
| 22 | Wordlists & Payload Resources | [docs/22-wordlists.md](docs/22-wordlists.md) | SecLists, rockyou, PayloadsAllTheThings |
| 23 | Reporting & Documentation | [docs/23-reporting.md](docs/23-reporting.md) | PwnDoc, Faraday, Dradis, Ghostwriter |
| 24 | Essential Utilities | [docs/24-utilities.md](docs/24-utilities.md) | curl, jq, socat, tmux, openssl, db clients |

---

## The "If You Only Install 20" shortlist

```
1.  Burp Suite           11. Responder
2.  Nmap                 12. Impacket (netexec, secretsdump)
3.  ffuf                 13. John + Hashcat
4.  gobuster/feroxbuster 14. sqlmap
5.  httpx                15. BloodHound
6.  nuclei               16. LinPEAS + WinPEAS
7.  subfinder + amass    17. Metasploit + msfvenom
8.  gau + waybackurls    18. Wireshark
9.  katana               19. chisel + ligolo-ng
10. Nikto + wpscan       20. SecLists + PayloadsAllTheThings
```

Install just those with:

```bash
sudo bash install.sh -c base,network,dns,subdomains,archive,webcontent,webvuln,webexploit,proxy,networkattack,cracking,ad,privesc,frameworks,tunneling,wordlists
```

(or simply run the full installer — it covers everything.)

---

## Pro tip: speed comes from the pipeline, not single tools

Default recon chain:

```bash
subfinder -d target.com -all | dnsx -silent | httpx -silent -title -tech-detect | \
  katana -silent -jc -d 3 | sort -u > endpoints.txt
```

Then feed `endpoints.txt` into **ffuf → nuclei → manual Burp validation**, in that order:

```bash
ffuf -u https://target.com/FUZZ -w ~/pentest-tools/seclists/Discovery/Web-Content/directory-list-2.3-medium.txt
nuclei -l endpoints.txt -severity medium,high,critical -o nuclei-findings.txt
```

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| A few `[FAIL]` lines in the report | Just re-run `sudo bash install.sh` — it is idempotent and retries only what is missing. |
| Tool not on PATH | Open a new shell or `source ~/.bashrc`; binaries live in `~/.local/bin`. |
| `pipx: command not found` | `python3 -m pip install --user pipx` then re-run. |
| Burp doesn't start | It needs Java: `sudo apt install default-jdk`, then `java -jar ~/pentest-tools/burpsuite_community.jar`. |
| Wi-Fi attacks don't work on WSL | Expected — see the WSL notes above. |
| Slow first run | `apt upgrade` + big downloads (Metasploit, Ghidra, Burp). Use `--no-update` to skip upgrading. |

## Repository layout

```
Tools-/
├── README.md          ← you are here
├── install.sh         ← the one-shot installer (Linux + WSL)
├── .gitignore
└── docs/              ← detailed tool reference (one file per category)
```
