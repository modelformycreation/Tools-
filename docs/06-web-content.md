# 6. Web Content Discovery & Fuzzing

Brute-force hidden directories, files, virtual hosts and parameters.
Installed by `install.sh` category `webcontent` (wordlists come from `wordlists`).

## Core tools

### ffuf `[CORE]`
The fastest web fuzzer. Directories, parameters, vhosts, headers, POST bodies — anything HTTP.

```bash
# directories
ffuf -u https://target.com/FUZZ -w ~/pentest-tools/seclists/Discovery/Web-Content/directory-list-2.3-medium.txt -mc 200,301,302,403

# virtual hosts
ffuf -u https://target.com -H "Host: FUZZ.target.com" -w subs.txt -fs 1234

# parameters
ffuf -u https://target.com/api?FUZZ=test -w params.txt -fw 18

# recursion
ffuf -u https://target.com/FUZZ -w wordlist.txt -recursion -recursion-depth 2 -o out.json -of json
```
*Install:* GitHub release binary.

### gobuster `[CORE]`
Reliable classic. Modes: `dir`, `dns`, `vhost`, `s3`, `fuzz`.

```bash
gobuster dir -u https://target.com -w directory-list-2.3-medium.txt -x php,txt,bak -t 50
gobuster vhost -u https://target.com -w wordlist.txt --append-domain
gobuster dns -d target.com -w subdomains.txt
```
*Install:* apt `gobuster`.

### feroxbuster `[CORE]`
Rust fuzzer with recursion, smart 403/429 handling, auto-bak file discovery and a live interactive UI.

```bash
feroxbuster -u https://target.com -w wordlist.txt --depth 2 --auto-bail
feroxbuster -u https://target.com -x php,aspx,json --filter-status 404
```
*Install:* apt `feroxbuster` (Debian/Ubuntu/Kali).

### Arjun `[CORE]`
HTTP **parameter** discovery — finds undocumented GET/POST/JSON parameters even when you have no hint they exist.

```bash
arjun -u https://target.com/api/endpoint
arjun -u https://target.com/search -m POST
```
*Install:* GitHub release binary (pip fallback).

### httpx `[CORE]`
Probing engine: takes host lists and tells you which serve HTTP, with status, title, tech stack, TLS info and CDN detection. The glue between recon and fuzzing.

```bash
subfinder -d target.com | httpx -silent -title -tech-detect -status-code
httpx -l hosts.txt -cdn -asn -o live-web.txt
```
*Install:* GitHub release zip (`go install` fallback).

### wafw00f `[CORE]`
Detects which Web Application Firewall sits in front of the target — decides your evasion strategy.

```bash
wafw00f https://target.com
wafw00f -l targets.txt -o wafs.csv
```
*Install:* apt or pip.

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **dirsearch** | Python recursive dir brute forcer | `dirsearch -u https://target.com -e php,aspx` |
| **wfuzz** | Flexible fuzzer (params, auth, encodings) | `wfuzz -c -z file,wordlist.txt --hc 404 https://target.com/FUZZ` |
| **dirb** | The classic | slow but ever-present |
| **dotdotpwn** | Path traversal fuzzer | `dotdotpwn -m http -h target` |
| **ParamSpider** | Passive parameter mining from archives | `paramspider -d target.com` |
| **kiterunner** | API endpoint discovery | wordlists of API routes, not directories |
| **whatwaf** | Advanced WAF detection/evasion | suggests bypass payloads |
| **cdncheck** | CDN/WAF/origin classification | ProjectDiscovery companion to httpx |

## Wordlists to reach for (SecLists)

```
~/pentest-tools/seclists/Discovery/Web-Content/
├── common.txt                      ← fast first pass
├── directory-list-2.3-medium.txt   ← standard
├── raft-large-directories.txt      ← deep pass
├── api/api-endpoints.txt           ← API routes
~/pentest-tools/seclists/Discovery/Web-Content/burp-parameter-names.txt  ← Arjun/ffuf params
```

## Typical workflow

```bash
wafw00f https://target.com                              # know your enemy
ffuf -u https://target.com/FUZZ -w common.txt -mc all -fc 404
arjun -u https://target.com/api/v1/user                 # hidden params
cat archive-urls.txt | unfurl format path | sort -u     # build custom wordlist from history
```
