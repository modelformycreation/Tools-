# 24. Essential Utilities (Don't Forget)

The boring tools that do half the actual work. All installed by `install.sh` category `base` (or already on any sane distro).

## File transfer & web interaction

| Tool | Go-to uses |
|---|---|
| **curl** | Requests, uploads, headers: `curl -X POST -d @data.json -H 'Content-Type: application/json' url`; `curl -v` to debug TLS |
| **wget** | Recursive downloads: `wget -r --no-parent https://target.com/files/`; `wget -qO- url \| bash` |
| **nc / netcat** | Listeners, banners, port checks: `nc -zv target 80`; transfer: `nc -lvnp 443 > file` ↔ `nc ip 443 < file` |
| **ncat** | netcat + SSL: `ncat --ssl -lvnp 443` |
| **socat** | Relays, TTY shells: `socat file:`tty`,raw,echo=0 tcp-listen:443` |

## Traffic & analysis

| Tool | Go-to uses |
|---|---|
| **tcpdump / tshark** | see docs/11 |
| **strings / xxd / hexdump / objdump** | binary first-look (docs/19) |
| **jq** | JSON wrangling: `curl -s url \| jq -r '.items[].name'`; chain with every API |
| **openssl** | TLS probes & crypto: `openssl s_client -connect target:443`; `openssl enc -aes-256-cbc -pbkdf2 -in f -out f.enc` |
| **base64** | Encode/decode payloads & exfil tricks |

## Scripting languages

| Tool | Go-to uses |
|---|---|
| **python3** | `requests` for HTTP scripting, `scapy` for packets, `pwntools` for exploits |
| **go** | Build/compile the Go tools; fast one-off scanners |
| **git** | Everything is a repo |

## Session management

| Tool | Go-to uses |
|---|---|
| **tmux / screen** | Survive disconnects; split panes for listener + exploit + logs |
| **rlwrap** | Arrow-key/history on dumb shells: `rlwrap nc -lvnp 443` |

## Database clients

| Tool | When |
|---|---|
| **sqlite3** | `.sqlite`/`.db` files found during privesc/web tests: `sqlite3 app.db '.tables'` |
| **redis-cli** | Unauthenticated Redis → keys, sessions, RCE via module load |
| **mongosh** | MongoDB (NoSQL injection verification, data dumps) |
| **cqlsh** | Cassandra |
| **mysql/psql clients** | via `mysql-client` / `postgresql-client` when needed |

## One-liners worth memorizing

```bash
# quick static file server for file transfers
python3 -m http.server 8000

# upgrade a dumb shell to a TTY
python3 -c 'import pty; pty.spawn("/bin/bash")'    # then Ctrl-Z, stty raw -echo; fg

# recursive secret grep over a downloaded site
grep -rEo '(api[_-]?key|token|secret|password)\s*[:=]\s*\S+' ./site/ | sort -u

# watch a log for interesting words
tail -f /var/log/app.log | grep -iE 'error|password|token'

# port-forward without tools
ssh -L 8080:172.16.5.5:80 user@pivot        # local → remote web
ssh -R 9000:127.0.0.1:443 user@victim       # reverse
```
