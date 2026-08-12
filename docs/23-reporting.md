# 23. Reporting & Documentation

Findings you can't document didn't happen. Professional reporting platforms + note tools.
Installed by `install.sh` category `reporting`.

## Core tools

### PwnDoc `[CORE]`
Pentest report generator: multi-user, reusable templates, findings library, CVSS scoring, Word export. The modern self-hosted standard.

```bash
cd ~/pentest-tools/pwndoc && docker compose up -d     # backend on :8443
```
*Install:* clone (docker-compose stack).

### Faraday `[CORE]`
Vulnerability management + team collaboration platform: integrates with 80+ tools (Metasploit, Nmap, Burp, Nessus…), tracks findings across engagements.

```bash
cd ~/pentest-tools/faraday && docker compose up -d
faraday-cli tool run nmap -sV target        # push results from CLI
```
*Install:* clone (docker) — also packaged for Kali.

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **Dradis** | Report collaboration framework | CE edition cloned here; Pro is commercial |
| **Ghostwriter** | Django-based report/C2 management | SpecterOps; docker stack cloned |
| **CherryTree / Obsidian** | Structured note-taking | CherryTree via apt; Obsidian from vendor |
| **Metasploit reporting** | Built-in report export | `msfconsole: report` / workspace exports |
| **XMind / draw.io** | Mind maps & attack trees | visualize attack paths |

## Note-taking template (per engagement)

```
00-admin/          scope, RoE, credentials vault (encrypted)
01-recon/          passive + active findings, screenshots
02-vulns/          one file per finding: description, repro, impact, evidence
03-report/         draft + final exports
```

Rules that save you:
1. Screenshot **everything** with timestamps (`flameshot`/`gnome-screenshot`).
2. Record exact commands as you run them (your shell history is evidence).
3. Every finding needs: what, where, how to reproduce, business impact, fix.
4. Store credentials in an encrypted store only — never in plain notes.
