# 5. Historical Data & Archive Mining

The web remembers everything: old endpoints, forgotten parameters, leaked files — often no longer linked but still live.
Installed by `install.sh` category `archive`.

## Core tools

### waybackurls `[CORE]`
Pull every URL the Wayback Machine has archived for a domain.

```bash
waybackurls target.com > wayback.txt
cat wayback.txt | grep -E '\.(js|json|xml|config)$'      # juicy files
cat wayback.txt | unfurl keys                              # with tomnomnom/unfurl
```
*Install:* `go install`.

### gau (GetAllUrls) `[CORE]`
Like waybackurls on steroids: Wayback **plus** Common Crawl, URLScan.io and AlienVault OTX.

```bash
gau target.com > gau.txt
gau --subs target.com --threads 5
cat gau.txt | grep '?' | sort -u > with-params.txt        # parameter hunting
```
*Install:* `go install`.

### katana `[CORE]`
ProjectDiscovery's next-gen crawler. Active crawling (headless Chrome supported) + passive archive sources in one tool.

```bash
katana -u https://target.com -d 3 -jc -kf all -o crawled.txt
katana -list live-web.txt -headless -aff -silent
# -jc  → JS crawling,  -aff → affiliate/linked domains,  -kf → known files (robots.txt, sitemap.xml)
```
*Install:* `go install`.

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **waymore** | Enhanced Wayback extraction | filtering, date ranges, mode `response` to download pages: `waymore -i target.com -mode U` |
| **gospider** | Fast crawler, JS endpoint discovery | `gospider -s https://target.com -d 3 --js` |
| **hakrawler** | Lightweight Go crawler | `echo https://target.com \| hakrawler -plain` |
| **urlscan.io (web)** | Third-party crawl history | https://urlscan.io |

## What to do with the URL gold

```bash
# 1. collect
gau --subs target.com | sort -u > archive-urls.txt
waybackurls target.com >> archive-urls.txt

# 2. endpoints nobody links to anymore
cat archive-urls.txt | grep -iE 'admin|backup|old|test|dev|staging' | sort -u

# 3. parameters → feed to XSS/SQLi scanners
cat archive-urls.txt | grep '?' | httpx -mc 200 | dalfox file

# 4. JS files → endpoint/secret mining (see docs/10)
cat archive-urls.txt | grep -E '\.js$' | httpx -mc 200 > js-files.txt
```
