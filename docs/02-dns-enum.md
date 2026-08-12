# 2. DNS Enumeration

DNS leaks hosts, mail servers, internal names and sometimes entire zones (AXFR).
Installed by `install.sh` category `dns` (plus `whois` from `base`).

## Core tools

### dnsrecon `[CORE]`
Comprehensive DNS enumeration: zone transfers (AXFR), brute force, SRV records, cache snooping, TLD expansion.

```bash
dnsrecon -d target.com -t std                 # standard record sweep
dnsrecon -d target.com -t axfr                # attempt zone transfer
dnsrecon -d target.com -D wordlist.txt -t brt # subdomain brute force
dnsrecon -d target.com -t srv,soa,mx,ns
```
*Install:* apt `dnsrecon`.

### dnsenum `[CORE]`
AXFR attempts + brute force + reverse-lookup chaining (resolves IPs back to names to find siblings).

```bash
dnsenum target.com
dnsenum --dnsserver 8.8.8.8 -f wordlist.txt target.com -o out.xml
```
*Install:* apt `dnsenum`.

### dnsx `[CORE]`
ProjectDiscovery's ultra-fast DNS resolver/validator. The glue of every recon pipeline: resolves, filters wildcards, extracts records.

```bash
subfinder -d target.com | dnsx -silent                 # keep only resolving hosts
cat hosts.txt | dnsx -a -resp-only                     # IPs only
cat hosts.txt | dnsx -cname -resp                      # CNAME takeover hunting
dnsx -l hosts.txt -wildcard-filter                     # drop wildcard junk
```
*Install:* `go install`.

### dig / host / nslookup `[CORE]`
The built-ins. Know them cold.

```bash
dig +short target.com A
dig axfr target.com @ns1.target.com          # manual zone transfer
dig target.com any +noall +answer
host -t mx target.com
```
*Install:* apt `dnsutils` (base category).

### whois `[CORE]`
Registration data: registrant org, dates, name servers, ASN/IP ownership (`whois -h whois.radb.net -- '-i origin AS12345'`).

```bash
whois target.com
whois 8.8.8.8
```
*Install:* apt `whois` (base category).

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **fierce** | Recursive DNS scanning | finds adjacent IPs via reverse lookups |
| **MassDNS** | High-speed DNS brute forcing | built from source here; pair with SecLists DNS wordlists: `massdns -r resolvers.txt -t A -o S subs.txt -w out.txt` |
| **ShuffleDNS** | Mass DNS resolution wrapper | wildcard-aware front-end over massdns |
| **tlsx** | TLS/cert grabbing | SAN extraction → more subdomains: `tlsx -host target.com -san` |
| **dnstwist** | Typosquatting / similarity | phishing detection & attack-surface twins |
| **dnsgen** | Permutation generator | `dnsgen subs.txt` feeds brute forcers |
| **DNSDumpster (web)** | Free online DNS mapping | https://dnsdumpster.com |
| **cloudflare enum** | Cloudflare origin hunting | historical IP / cert tricks |

## Typical workflow

```bash
whois target.com                                  # registrant + name servers
dnsrecon -d target.com -t std,axfr
subfinder -d target.com | dnsx -silent | tee hosts.txt
cat hosts.txt | dnsx -cname -resp | grep cname    # takeover candidates
```
