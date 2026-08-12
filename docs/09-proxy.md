# 9. Proxy / Interception (Mandatory)

No serious web testing happens without an intercepting proxy. This category is non-optional.
Installed by `install.sh` category `proxy`.

## Core tools

### Burp Suite `[CORE]` — the industry standard
Proxy, Repeater, Intruder, Scanner (Pro), Decoder, Comparer, Sequencer, Extender.

```bash
java -jar ~/pentest-tools/burpsuite_community.jar
```
*Install:* official Community jar downloaded to `~/pentest-tools/` (needs Java: `sudo apt install default-jdk`).

**Essential extensions (BApp Store):**

| Extension | Why |
|---|---|
| **Turbo Intruder** | Race conditions & high-speed brute force |
| **Logger++** | Advanced logging/filtering of all traffic |
| **Autorize** | Automatic authorization/IDOR testing |
| **AuthMatrix** | Permission matrix across users/roles |
| **Active Scan++** | Extra scanner checks (host header, cache poisoning) |
| **Collaborator Everywhere** | Backend pingback discovery |
| **HTTP Request Smuggler** | Smuggling detection/exploitation |
| **Param Miner** | Web cache poisoning, hidden params |
| **Copy as Python Requests** | Reproduce any request in code |

### OWASP ZAP `[CORE]` — free alternative
Proxy + scanner + automation framework. Great in CI pipelines.

```bash
zap.sh    # GUI    (installed by the webvuln category)
```

### mitmproxy `[CORE]`
Scriptable CLI/Python MITM proxy — the automation king.

```bash
mitmproxy                      # interactive TUI
mitmdump -w traffic.flow       # record
mitmdump -s myscript.py        # scriptable interception
mitmweb                        # browser-based UI
```
*Install:* pipx.

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **Caido** | Modern lightweight proxy (Rust, web UI) | growing fast; CLI installed here |
| **Fiddler** | Windows debugging proxy | dev-focused |
| **Proxify** | ProjectDiscovery proxy for pipelines | captures traffic into pipelines |

## Proxy workflow essentials

1. **Scope** the target host immediately (Burp: Target → Scope).
2. **Certificate**: install the proxy CA in the browser (`http://burp` → download CA).
3. Walk the app manually first: click every function, build proxy history.
4. Send interesting requests to **Repeater**, mutate, observe.
5. Use **Autorize** for horizontal/vertical privilege checks on every endpoint.
6. For mobile apps: same proxy, device configured to it (see docs/20).
