# 22. Wordlists & Payload Resources

The ammunition. The installer puts these in `/usr/share/wordlists` and `~/pentest-tools/`.
Installed by `install.sh` category `wordlists`.

## Core resources

### SecLists `[CORE]`
**THE** collection — usernames, passwords, directories, DNS names, fuzzing strings, payloads.

```bash
~/pentest-tools/seclists/
├── Discovery/Web-Content/          # dirbusting wordlists (common → raft-large)
├── Discovery/DNS/                  # subdomain brute lists
├── Discovery/Variables/            # parameter names
├── Passwords/                      # rockyou variants, leaked lists, keyboard walks
├── Usernames/                      # xato, twitter, names lists
├── Fuzzing/                        # LFI, XSS, SQLi, SSTI, command injection
└── API/                            # API routes & objects
```
*Install:* apt `seclists` + git mirror in `~/pentest-tools/seclists`.

### rockyou.txt `[CORE]`
The classic 14M-password leak. First offline-cracking pass, always.

```bash
/usr/share/wordlists/rockyou.txt       # installer unpacks it from rockyou.txt.gz
```

### PayloadsAllTheThings `[CORE]`
Cheat-sheet payloads for **every** vulnerability class, with methodology notes: SQLi, XSS, SSTI, SSRF, XXE, deserialization, JWT, OAuth, LDAP…

```bash
~/pentest-tools/payloads-all-the-things/
# e.g. Server Side Injection/ → SSTI payloads per engine (Jinja2, Twig, Freemarker…)
```
*Install:* git mirror.

## Situational / niche

| Resource | Purpose | Notes |
|---|---|---|
| **FuzzDB** | Attack/fuzz patterns | clone in `~/pentest-tools/fuzzdb` |
| **PayloadBox** | Massive SQLi/XSS payload generators | clones: `payloadbox-sqli`, `payloadbox-xss` |
| **GTFOBins** | Misuse legit *nix binaries (PE, escapes) | https://gtfobins.github.io |
| **LOLBAS** | Living-off-the-land Windows binaries | https://lolbas-project.github.io |
| **HackTricks** | The encyclopedia of techniques | https://book.hacktricks.wiki |
| **nmap NSE scripts** | 600+ scanning scripts | `/usr/share/nmap/scripts` |
| **nuclei-templates** | 9000+ scanner templates | auto-downloaded by nuclei |

## Wordlist strategy

```bash
# 1. start generic-fast
ffuf -w .../common.txt -u https://target.com/FUZZ

# 2. escalate size
.../directory-list-2.3-medium.txt → raft-large

# 3. target-specific (CeWL from the site, docs/12)
cewl -d 3 -m 5 -w target.txt https://target.com

# 4. mutate: prepend/append years, leetspeak, case toggles
hashcat --stdout target.txt -r rules/best64.rule > mutated.txt

# 5. payload classes: copy from PayloadsAllTheThings into ffuf/wfuzz wordlists
```
