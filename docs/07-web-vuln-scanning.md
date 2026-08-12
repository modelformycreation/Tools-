# 7. Web Vulnerability Scanning

Automated scanning for known CVEs, misconfigurations, CMS issues and TLS weaknesses.
Installed by `install.sh` category `webvuln`.

## Core tools

### nuclei `[CORE]`
Template-based scanner with thousands of community templates (CVEs, exposures, misconfigs, takeovers). The modern default for web scanning.

```bash
nuclei -u https://target.com
nuclei -l live-web.txt -severity medium,high,critical -o findings.txt
nuclei -u https://target.com -tags cve,exposure,takeover
nuclei -u https://target.com -t http/technologies/     # fingerprinting
nuclei -update-templates                                 # keep templates fresh
```
*Install:* GitHub release zip (`go install` fallback). Templates auto-download on first run.

### Nikto `[CORE]`
The classic web server scanner: outdated software, dangerous files, default installs, server misconfig. Noisy and slow — run it while you do other work.

```bash
nikto -h https://target.com -o nikto-report.html
nikto -h target.com -p 8443 -ssl -Tuning 9              # SQLi-focused tuning
```
*Install:* apt `nikto`.

### OWASP ZAP `[CORE]`
Full-featured scanner **and** intercepting proxy (see docs/09). Automated spider + active scan, plus scripting and add-ons.

```bash
zap-baseline.py -t https://target.com                    # passive quick scan
zap-full-scan.py -t https://target.com -r report.html    # full active scan
zap-api-scan.py -t https://target.com/openapi.json -f openapi
```
*Install:* official ZAP installer script.

### wpscan `[CORE]`
WordPress-specific: core version, plugins, themes, users, and matching CVEs.

```bash
wpscan --url https://target.com --enumerate vp,vt,u
wpscan --url https://target.com --api-token <TOKEN> --enumerate ap    # all plugins vs vuln DB
```
*Install:* apt `wpscan` (free API token from wpscan.com increases detail).

### TestSSL.sh / sslscan / sslyze `[CORE]`
TLS/SSL configuration audits: weak ciphers, expired certs, Heartbleed, ROBOT, HSTS.

```bash
testssl.sh https://target.com
sslscan target.com
sslyze --regular target.com:443
```
*Install:* apt `testssl.sh sslscan` + pip `sslyze`.

### wappalyzer / whatweb `[CORE]`
Tech-stack fingerprinting: CMS, frameworks, JS libraries, servers, analytics.

```bash
whatweb -a 3 https://target.com
```
*Install:* apt `whatweb`. (wappalyzer is a browser extension.)

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **Arachni** | Ruby web app scanner | archived project, still useful |
| **skipfish** | Google's old active scanner | fast C-based |
| **joomscan** | Joomla scanner | `joomscan -u target.com` |
| **droopescan** | Drupal scanner | `droopescan scan drupal -u target.com` |
| **CMSmap / CMSeek** | Generic CMS detection + scanning | auto-detects CMS first |
| **Retire.js** | Vulnerable JS library detection | `retire --path ./jsdir` / Burp ext |
| **OWASP Dependency-Check** | Dependency CVE checking | for dev-team reports |
| **aquatone / gowitness / Eyewitness** | Screenshot hosts at scale | `cat live-web.txt \| gowitness file -f -` |
| **A2SV** | SSL scanner with PoCs | older, niche |

## Typical workflow

```bash
httpx -l alive.txt -title -tech-detect > live-web.txt     # what's alive + what stack
nuclei -l live-web.txt -severity high,critical -o crit.txt
nuclei -l live-web.txt -tags exposure,misconfig -o info.txt
gowitness file -f live-web.txt                             # visual triage
testssl.sh https://target.com                              # TLS audit
wpscan --url https://wp.target.com --enumerate vp,u        # if WordPress
```
