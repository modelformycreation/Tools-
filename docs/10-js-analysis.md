# 10. JavaScript / Client-Side Analysis

Modern web apps ship their whole API surface inside JavaScript bundles. Mining JS files finds hidden endpoints, debug routes and — regularly — hardcoded secrets.
Installed by `install.sh` categories `archive` (LinkFinder, SecretFinder) and `webcontent` (subjs).

## Core tools

### LinkFinder `[CORE]`
Extracts endpoints and parameters from JS files using regex on string literals.

```bash
python3 linkfinder.py -i https://target.com/static/app.js -o cli
python3 linkfinder.py -i 'https://target.com/*.js' -o results.html
cat js-files.txt | xargs -I{} python3 linkfinder.py -i {} -o cli
```
*Install:* git clone → `~/pentest-tools/LinkFinder`.

### SecretFinder `[CORE]`
Hunts hardcoded secrets — API keys, AWS tokens, private keys, passwords — inside JS.

```bash
python3 secretfinder.py -i https://target.com/static/app.js -o cli
python3 secretfinder.py -i file.js -o csv
```
*Install:* git clone → `~/pentest-tools/SecretFinder`.

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **subjs** | Fast JS file discovery for domains | `subjs -u target.com` (go install) |
| **JSParser** | Python JS parsing + endpoint extraction | older |
| **GetJS** | Bulk JS file downloader | `getjs -u target.com` |
| **JSFinder** | Passive JS endpoint discovery | aggregates archive sources |

## Pipeline: from live hosts to leaked secrets

```bash
# 1. find JS files on live hosts and in archives
echo target.com | subjs > js-live.txt
cat archive-urls.txt | grep -E '\.js(\?|$)' >> js-live.txt
sort -u js-live.txt | httpx -mc 200 > js-200.txt

# 2. endpoints
python3 ~/pentest-tools/LinkFinder/linkfinder.py -i js-200.txt -o cli | sort -u

# 3. secrets
python3 ~/pentest-tools/SecretFinder/SecretFinder.py -i js-200.txt -o cli

# 4. quick regex sweep for extra coverage
cat js-200.txt | xargs -I{} curl -s {} | \
  grep -aEo '(api[_-]?key|secret|token|password|aws_access_key_id)\s*[:=]\s*["'"'"'][^"'"'"']+' | sort -u
```

> Any secret found in client-side JS is a reportable finding — verify whether it's scoped/rotatable before escalating.
