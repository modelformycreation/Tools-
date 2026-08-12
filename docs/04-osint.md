# 4. OSINT & Passive Recon

Open-source intelligence: everything you can learn **without touching the target's infrastructure**.
Installed by `install.sh` category `osint`.

## Core tools

### theHarvester `[CORE]`
Harvests emails, subdomains, hosts, employee names from search engines, PGP keyservers and public APIs.

```bash
theHarvester -d target.com -b all
theHarvester -d target.com -b google,bing,linkedin -f report.html
```
*Install:* git clone + isolated venv → `theHarvester` command.

### recon-ng `[CORE]`
Modular OSINT framework ("Metasploit for recon"). Workspaces, marketplace of modules, API-key driven.

```bash
recon-ng
[recon-ng][default] > marketplace install all
[recon-ng][default] > modules load recon/domains-hosts/hackertarget
[recon-ng][default][hackertarget] > options set SOURCE target.com
[recon-ng][default][hackertarget] > run
```
*Install:* git clone + venv → `recon-ng` command.

### SpiderFoot `[CORE]`
Automated OSINT correlation across 200+ sources: emails, breaches, DNS, certs, dark web mentions, geo data. Web UI.

```bash
spiderfoot -l 127.0.0.1:5001        # then browse to http://127.0.0.1:5001
```
*Install:* git clone + venv → `spiderfoot` command (heavy deps).

### Shodan CLI `[CORE]`
Search engine for internet-connected devices: open ports, banners, vulns, screenshots.

```bash
shodan init <API_KEY>
shodan search "hostname:target.com"
shodan search --fields ip_str,port,org "ssl.cert.subject.CN:target.com"
shodan download --limit 1000 out.json.gz "org:'Target Corp'"
```
*Install:* pip (`shodan`).

### ExifTool `[CORE]`
Extract metadata (authors, software, GPS, internal paths) from images, PDFs, Office docs — often leaks internal hostnames.

```bash
exiftool document.pdf
exiftool -gps:all -csv *.jpg
exiftool -author -creator -all:all *.docx
```
*Install:* apt `libimage-exiftool-perl`.

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **Maltego** | Graph-based link analysis | commercial/community edition, GUI |
| **Censys CLI** | Asset search via certs/services | `censys search "services.tls.certificates.leaf.names: target.com"` |
| **Sherlock / Maigret** | Username enumeration across social platforms | `sherlock username` / `maigret username` |
| **holehe** | Check which sites an email is registered on | `holehe email@gmail.com` (uses password-reset probes, no login) |
| **PhoneInfoga** | Phone number OSINT | `phoneinfoga scan -n +1234567890` |
| **FOCA** | Document metadata extraction | Windows GUI counterpart to ExifTool |
| **pagodo** | Automated Google dorking | `pagodo -d target.com -g dorks.txt` |
| **GHDB (web)** | Google Hacking Database | https://www.exploit-db.com/google-hacking-database |
| **gitdorker** | GitHub dorking at scale | needs GitHub token; finds secrets/keys in repos |
| **gitfive** | Deep GitHub user/org recon | `gitfive track username` |
| **Manual dorks** | `site:`, `inurl:`, `filetype:`, `intitle:` | still unbeatable for targeted finds |

## Classic Google dork starters

```
site:target.com filetype:pdf
site:target.com ext:log | ext:sql | ext:bak
site:target.com inurl:admin
"target.com" site:pastebin.com
site:*.target.com -www
```

## Typical workflow

```bash
theHarvester -d target.com -b all -f harvest.html
shodan search "ssl.cert.subject.CN:target.com" --fields ip_str,port
holehe victim@target.com        # with consent
exiftool *.pdf                  # docs scraped from the site
```
