# 3. Subdomain Enumeration

Find every subdomain: passive sources first (no traffic to target), active brute force second.
Installed by `install.sh` category `subdomains`.

## Core tools

### subfinder `[CORE]`
Fast **passive** subdomain discovery from 30+ sources (crt.sh, VirusTotal, SecurityTrails, AlienVault…). Add API keys in `~/.config/subfinder/provider-config.yaml` for much better coverage.

```bash
subfinder -d target.com -all -o subs.txt
subfinder -d target.com -silent -recursive
subfinder -dL domains.txt -all -o all-subs.txt
```
*Install:* `go install`.

### Amass `[CORE]`
The deep one: passive + active enumeration, DNS brute forcing, API correlation and a graph database to track attack surface over time. Slower, but finds what others miss.

```bash
amass enum -passive -d target.com -o amass-passive.txt
amass enum -active -d target.com -brute -w wordlist.txt
amass intel -org "Target Corp"        # find domains by org name
amass intel -asn AS12345
```
*Install:* GitHub release zip.

### crt.sh `[CORE]` (web)
Certificate Transparency log search — often the single best passive source.

```bash
curl -s "https://crt.sh/?q=%25.target.com&output=json" | jq -r '.[].name_value' | sort -u
```

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **assetfinder** | Quick passive collection | `assetfinder --subs-only target.com` |
| **Findomain** | Fast passive finder | multi-source, alerting/monitoring modes |
| **Sublist3r** | Classic multi-source enum | older but still finds strays |
| **puredns** | Brute force + wildcard filtering | wraps massdns; `puredns brute wordlist.txt domain.com` |
| **httprobe** | Check which subs serve HTTP/S | `cat subs.txt \| httprobe` |
| **gobuster (dns mode)** | DNS brute with wordlists | `gobuster dns -d target.com -w subs.txt` |
| **dnsgen** | Permutations of known subs | feeds puredns/massdns |
| **Censys / Shodan search** | Certs/SAN based discovery | `shodan search "ssl.cert.subject.cn:target.com"` |

## Typical workflow

```bash
# passive first — zero traffic to target
subfinder -d target.com -all | sort -u > subs-passive.txt
amass enum -passive -d target.com >> subs-passive.txt
curl -s "https://crt.sh/?q=%25.target.com&output=json" | jq -r '.[].name_value' \
  | sed 's/\*\.//g' | sort -u >> subs-passive.txt

# resolve & probe
sort -u subs-passive.txt | dnsx -silent > alive.txt
cat alive.txt | httpx -silent -title -tech-detect > live-web.txt

# optional active brute (only with authorization)
puredns brute ~/pentest-tools/seclists/Discovery/DNS/subdomains-top1million-5000.txt target.com
```
