#!/usr/bin/env bash
# =============================================================================
#  Arsenal.sh — One-shot offensive-security toolkit installer
#  ---------------------------------------------------------------------------
#  Installs ~160 recon / exploitation / post-exploitation tools on Linux
#  and WSL (Debian, Ubuntu, Kali). Best-effort support for Fedora/Arch.
#
#  Usage:
#     sudo bash install.sh                    # install everything
#     bash install.sh --list                  # show categories and exit
#     sudo bash install.sh -c base,recon      # install selected categories
#     sudo bash install.sh --no-update        # skip apt update/upgrade
#     sudo bash install.sh --tools-dir /opt/pentest
#
#  Design goals:
#    * Never dies mid-run: every installer is wrapped so one failure cannot
#      abort the rest. A full report is printed at the end.
#    * Idempotent: safe to re-run; already-installed tools are skipped.
#    * Everything lands in $TOOLS_DIR (default ~/pentest-tools) and is linked
#      into ~/.local/bin — the tools are on PATH after `source ~/.bashrc`.
#
#  ⚠ Only use these tools against systems you own or are authorized to test.
# =============================================================================
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
export PIP_BREAK_SYSTEM_PIP=1            # PEP-668 compat for pip installs
export PIPX_HOME="${PIPX_HOME:-$HOME/.local/pipx}"
export PIPX_BIN_DIR="$HOME/.local/bin"
export GOPATH="${GOPATH:-$HOME/go}"
export PATH="$HOME/.local/bin:$GOPATH/bin:/usr/local/go/bin:/usr/local/bin:$PATH"
export GIT_TERMINAL_PROMPT=0
CURL="curl -fsSL --retry 2 --connect-timeout 20"

# ------------------------------ knobs ----------------------------------------
TOOLS_DIR="${TOOLS_DIR:-$HOME/pentest-tools}"
BIN_DIR="$HOME/.local/bin"
WORDLIST_DIR="/usr/share/wordlists"
DO_UPDATE=1
DO_PACKAGES=1
GO_VERSION="1.23.4"
GH="https://github.com"
declare -a REQUESTED_CATS=()

# ------------------------------ cosmetics ------------------------------------
if [[ -t 1 ]]; then
  RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[0;33m'; CYAN=$'\033[0;36m'
  BOLD=$'\033[1m'; DIM=$'\033[2m'; RESET=$'\033[0m'
else
  RED=""; GREEN=""; YELLOW=""; CYAN=""; BOLD=""; DIM=""; RESET=""
fi
LOG_FILE="${TMPDIR:-/tmp}/arsenal-install.$$.log"
: > "$LOG_FILE" 2>/dev/null || LOG_FILE="/tmp/arsenal-install.$$.log"
ok()   { printf '%s\n' "${GREEN}[OK]${RESET}   $*"; }
info() { printf '%s\n' "${CYAN}[..]${RESET}   $*"; }
warn() { printf '%s\n' "${YELLOW}[WARN]${RESET} $*"; }
err()  { printf '%s\n' "${RED}[FAIL]${RESET} $*"; }
hr()   { printf '%s\n' "${DIM}------------------------------------------------------------------------${RESET}"; }

declare -a SUCCESS_LIST=() FAIL_LIST=() SKIP_LIST=()
mark_ok()   { SUCCESS_LIST+=("$1"); ok "$1"; return 0; }
mark_fail() { FAIL_LIST+=("$1"); err "$1${2:+ — $2}"; return 1; }
mark_skip() { SKIP_LIST+=("$1"); return 0; }

# ------------------------------ helpers --------------------------------------
have() { command -v "$1" >/dev/null 2>&1; }

need_root() {
  if [[ $EUID -ne 0 ]]; then
    if have sudo; then
      info "Re-executing as root (sudo)…"
      exec sudo -E bash "$0" "$@"
    fi
    err "Run as root or install sudo first."; exit 1
  fi
}

# safe_exec <label> <command...>  — run installer, record pass/fail, never abort
safe_exec() {
  local label="$1"; shift
  if "$@" >>"$LOG_FILE" 2>&1; then
    mark_ok "$label"
  else
    mark_fail "$label" "$(tail -n 2 "$LOG_FILE" 2>/dev/null | tr '\n' ' ' | cut -c1-160)"
    return 1
  fi
}

# pkg <pkgs...> — core packages; batch install with per-package retry
pkg() {
  local label="$*"
  case "$PKG_MGR" in
    apt)
      if apt-get install -y "$@" >>"$LOG_FILE" 2>&1; then mark_ok "pkg: $label"; return 0; fi
      local p n=0
      for p in "$@"; do
        if apt-get install -y "$p" >>"$LOG_FILE" 2>&1; then n=$((n+1)); else mark_fail "pkg: $p" "not in repos"; fi
      done
      (( n > 0 )) && return 0 || return 1
      ;;
    dnf)    safe_exec "pkg: $label" dnf install -y "$@" ;;
    pacman) safe_exec "pkg: $label" pacman -S --noconfirm --needed "$@" ;;
    zypper) safe_exec "pkg: $label" zypper install -y "$@" ;;
    *)      mark_fail "pkg: $label" "no supported package manager"; return 1 ;;
  esac
}

# pkg_opt <pkgs...> — optional packages; failures are silent skips
pkg_opt() {
  local label="$*"
  case "$PKG_MGR" in
    apt)
      apt-get install -y "$@" >>"$LOG_FILE" 2>&1 && { ok "pkg: $label"; return 0; }
      local p any=0
      for p in "$@"; do apt-get install -y "$p" >>"$LOG_FILE" 2>&1 && any=1; done
      (( any )) && ok "pkg: $label (partial)" || mark_skip "pkg: $label"
      ;;
    *) pkg "$@" ;;
  esac
}

# clone_repo <label> <url> [dest]  — git clone --depth 1 into TOOLS_DIR
clone_repo() {
  local label="$1" url="$2" dest="${3:-}"
  local name="${dest:-$(basename "${url%.git}")}"
  if [[ -d "$TOOLS_DIR/$name/.git" ]]; then
    ( cd "$TOOLS_DIR/$name" && git pull --ff-only ) >>"$LOG_FILE" 2>&1 || true
    mark_ok "$label (present, updated)"; return 0
  fi
  safe_exec "$label" git clone --quiet --depth 1 "$url" "$TOOLS_DIR/$name"
}

# latest_tag <owner/repo> — echo latest release tag via GitHub API
latest_tag() {
  $CURL "https://api.github.com/repos/$1/releases/latest" 2>/dev/null \
    | grep -m1 '"tag_name"' | sed -E 's/.*"tag_name":[[:space:]]*"([^"]+)".*/\1/'
}

# gorelease <label> <owner/repo> <asset-pattern-ERE> <install-name> [dest-dir]
# Downloads the matching asset of the latest GitHub release, unpacks it if it
# is an archive, and installs the binary as <install-name> (default ~/.local/bin)
gorelease() {
  local label="$1" repo="$2" pattern="$3" out="$4" dest="${5:-$BIN_DIR}"
  have unzip || { [[ "$PKG_MGR" == apt ]] && apt-get install -y unzip >>"$LOG_FILE" 2>&1; } || true
  local page urls url exp tmp d bin
  page="$($CURL "$GH/$repo/releases/latest" 2>>"$LOG_FILE")" || { mark_fail "$label" "release page fetch failed"; return 1; }
  # Asset links may be embedded directly or lazy-loaded via expanded_assets
  urls="$(printf '%s' "$page" | grep -oE "(/|https://github\\.com/)$repo/releases/download/[^\"]*" || true)"
  if [[ -z "$urls" ]]; then
    exp="$(printf '%s' "$page" | grep -oE "$repo/releases/expanded_assets/[^\"]*" | head -1)"
    if [[ -n "$exp" ]]; then
      urls="$($CURL "$GH/$exp" 2>>"$LOG_FILE" | grep -oE "(/|https://github\\.com/)$repo/releases/download/[^\"]*" || true)"
    fi
  fi
  url="$(printf '%s\n' "$urls" | grep -iE "$pattern" | head -1)"
  case "$url" in https://*) ;; *) url="$GH$url" ;; esac
  if [[ -z "$url" || "$url" == "$GH" ]]; then mark_fail "$label" "no release asset matching '$pattern'"; return 1; fi
  tmp="$(mktemp)"
  if ! $CURL -o "$tmp" "$url" >>"$LOG_FILE" 2>&1; then mark_fail "$label" "download failed"; rm -f "$tmp"; return 1; fi
  mkdir -p "$dest"
  case "$url" in
    *.zip)
      d="$(mktemp -d)"; unzip -q -o "$tmp" -d "$d" >>"$LOG_FILE" 2>&1 || { mark_fail "$label" "unzip failed"; rm -rf "$tmp" "$d"; return 1; } ;;
    *.tar.gz|*.tgz)
      d="$(mktemp -d)"; tar -xzf "$tmp" -C "$d" >>"$LOG_FILE" 2>&1 || { mark_fail "$label" "tar failed"; rm -rf "$tmp" "$d"; return 1; } ;;
    *.tar.xz)
      d="$(mktemp -d)"; tar -xJf "$tmp" -C "$d" >>"$LOG_FILE" 2>&1 || { mark_fail "$label" "tar failed"; rm -rf "$tmp" "$d"; return 1; } ;;
    *.gz)  d="$(mktemp -d)"; gunzip -c "$tmp" > "$d/$out" 2>>"$LOG_FILE" ;;
    *.xz)  d="$(mktemp -d)"; xz -dc  "$tmp" > "$d/$out" 2>>"$LOG_FILE" ;;
    *)     d=""; ;;
  esac
  if [[ -n "$d" ]]; then
    bin="$(find "$d" -type f -name "$out" 2>/dev/null | head -1)"
    [[ -z "$bin" ]] && bin="$(find "$d" -type f -perm -u+x 2>/dev/null | head -1)"
    [[ -z "$bin" ]] && bin="$(find "$d" -type f 2>/dev/null | head -1)"
    if [[ -n "$bin" ]]; then install -m755 "$bin" "$dest/$out"; else mark_fail "$label" "no payload in archive"; rm -rf "$tmp" "$d"; return 1; fi
    rm -rf "$d"
  else
    install -m755 "$tmp" "$dest/$out"
  fi
  rm -f "$tmp"
  chmod +x "$dest/$out" 2>/dev/null
  if [[ -f "$dest/$out" ]]; then mark_ok "$label"; else mark_fail "$label"; return 1; fi
}

# pip_install <label> <pip-spec> — pipx when possible, else user pip
pip_install() {
  local label="$1" spec="$2"
  if have pipx && [[ "$spec" != git+* ]]; then
    safe_exec "$label" pipx install --force "$spec" && return 0
  fi
  if have python3; then
    safe_exec "$label" python3 -m pip install --user --upgrade "$spec"
  else
    mark_fail "$label" "python3 missing"; return 1
  fi
}

# pipx_force <label> <spec> — pipx even for git+ URLs
pipx_force() {
  local label="$1" spec="$2"
  if have pipx; then safe_exec "$label" pipx install --force "$spec"
  else mark_fail "$label" "pipx missing (run base category first)"; return 1; fi
}

link_tool() {  # link_tool <path> <name>
  [[ -f "$1" ]] && { install -m755 "$1" "$BIN_DIR/$2" 2>/dev/null || ln -sf "$1" "$BIN_DIR/$2"; }
}

# venv_tool <label> <reldir> <reqfile> <entrypoint...> — clone already done;
# builds an isolated venv and creates a wrapper in ~/.local/bin
venv_tool() {
  local label="$1" dir="$TOOLS_DIR/$2" req="$3"; shift 3
  if [[ ! -d "$dir" ]]; then mark_fail "$label" "clone missing"; return 1; fi
  if python3 -m venv "$dir/.venv" >>"$LOG_FILE" 2>&1 \
     && "$dir/.venv/bin/pip" install -q -r "$dir/$req" >>"$LOG_FILE" 2>&1; then
    local entry="$1"; shift
    local target="$dir/.venv/bin/$entry"
    [[ -x "$target" ]] || target="$dir/$entry"
    [[ -e "$target" ]] || target="$dir/$entry.py"
    { printf '#!/usr/bin/env bash\ncd "%s" && exec "%s" "%s" "$@"\n' "$dir" "$dir/.venv/bin/python" "$target"; } > "$BIN_DIR/$entry"
    chmod +x "$BIN_DIR/$entry"
    mark_ok "$label"
  else
    mark_fail "$label" "venv/deps failed (see $LOG_FILE)"
    return 1
  fi
}

# =============================================================================
#  Environment detection
# =============================================================================
detect_env() {
  IS_WSL=0
  if grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null || [[ -n "${WSL_DISTRO_NAME:-}" ]]; then
    IS_WSL=1
  fi
  DISTRO="unknown"; PKG_MGR=""
  if [[ -r /etc/os-release ]]; then
    DISTRO="$(. /etc/os-release && echo "${ID:-unknown}")"
  fi
  if   have apt-get; then PKG_MGR=apt
  elif have dnf;     then PKG_MGR=dnf
  elif have pacman;  then PKG_MGR=pacman
  elif have zypper;  then PKG_MGR=zypper
  fi
  if ! have curl && [[ "$PKG_MGR" == apt ]]; then
    apt-get update -qq >>"$LOG_FILE" 2>&1; apt-get install -y curl ca-certificates >>"$LOG_FILE" 2>&1
  fi
  NPROC=$(nproc 2>/dev/null || echo 2)

  hr
  printf '%s\n' "${BOLD}Arsenal.sh — environment${RESET}"
  printf '  %-12s %s\n' "distro:"  "$DISTRO"
  printf '  %-12s %s\n' "pkg mgr:" "${PKG_MGR:-none found}"
  printf '  %-12s %s\n' "WSL:"     "$( [[ $IS_WSL -eq 1 ]] && echo yes || echo no )"
  printf '  %-12s %s\n' "tools:"   "$TOOLS_DIR"
  printf '  %-12s %s\n' "bin:"     "$BIN_DIR"
  printf '  %-12s %s\n' "log:"     "$LOG_FILE"
  hr
  if [[ -z "$PKG_MGR" ]]; then err "No supported package manager (apt/dnf/pacman/zypper). Aborting."; exit 1; fi
  if [[ $IS_WSL -eq 1 ]]; then
    warn "WSL detected: Wi-Fi monitor mode & raw L2 attacks are limited here."
    warn "Network/web/AD/password/reversing categories work great on WSL."
  fi
  mkdir -p "$TOOLS_DIR" "$BIN_DIR"
}

cat_selected() {
  [[ ${#REQUESTED_CATS[@]} -eq 0 ]] && return 0
  local c; for c in "${REQUESTED_CATS[@]}"; do [[ "$c" == "$1" ]] && return 0; done
  return 1
}

# --------------------------- language runtimes -------------------------------
ensure_go() {
  have go && return 0
  info "Installing Go ${GO_VERSION}…"
  local arch; arch="$(uname -m)"; case "$arch" in x86_64) arch=amd64;; aarch64|arm64) arch=arm64;; *) arch=amd64;; esac
  if $CURL "https://go.dev/dl/go${GO_VERSION}.linux-${arch}.tar.gz" -o /tmp/go.tgz >>"$LOG_FILE" 2>&1 \
     && tar -C /usr/local -xzf /tmp/go.tgz >>"$LOG_FILE" 2>&1; then
    rm -f /tmp/go.tgz; ok "Go $GO_VERSION"; return 0
  fi
  rm -f /tmp/go.tgz; mark_fail "Go $GO_VERSION" "download/extract failed"; return 1
}

go_install() {  # go_install <label> <module@version> <bin-name>
  local label="$1" mod="$2" bin="$3"
  ensure_go || return 1
  safe_exec "$label" env CGO_ENABLED=0 GOFLAGS=-mod=mod go install "$mod"
  [[ -x "$GOPATH/bin/$bin" ]] && ln -sf "$GOPATH/bin/$bin" "$BIN_DIR/$bin"
  return 0
}

ensure_ruby() {
  have ruby && return 0
  pkg_opt ruby ruby-dev gem build-essential
}

# =============================================================================
#  Stage 0 — base system packages
# =============================================================================
install_base() {
  cat_selected base || cat_selected essentials || { mark_skip base; return; }
  printf '%s\n\n' "${BOLD}== Stage 0/3 — base system packages ==${RESET}"

  if [[ $DO_UPDATE -eq 1 && "$PKG_MGR" == apt ]]; then
    info "apt-get update && upgrade (this can take a while)…"
    apt-get update     >>"$LOG_FILE" 2>&1 || true
    apt-get upgrade -y >>"$LOG_FILE" 2>&1 || true
  fi

  if [[ "$PKG_MGR" == apt ]]; then
    pkg build-essential cmake autoconf automake libtool pkg-config git curl wget \
        ca-certificates gnupg lsb-release jq unzip xz-utils bzip2 zip p7zip-full \
        python3 python3-pip python3-venv python3-dev python3-setuptools pipx \
        sqlite3 openssl whois dnsutils tcpdump net-tools libpcap0.8-dev \
        libssl-dev libffi-dev zlib1g-dev libyaml-dev libxml2-dev libxslt1-dev \
        libcurl4-openssl-dev libpq-dev libgmp-dev libreadline-dev libjpeg-dev \
        screen tmux vim nano htop tree rlwrap socat sshpass ruby ruby-dev gem
    pkg_opt ncat nodejs npm golang-go default-jdk upx-ucl nasm dkms
    pkg_opt libvirt-dev libguestfs-dev
  else
    case "$PKG_MGR" in
      dnf)    safe_exec "pkg: core toolchain" dnf install -y git curl wget jq python3 python3-pip python3-devel \
                ruby ruby-devel gcc gcc-c++ make openssl-devel libffi-devel whois bind-utils tmip || true ;;
      pacman) safe_exec "pkg: core toolchain" pacman -S --noconfirm --needed base-devel git curl wget jq python python-pip ruby nmap ;;
      zypper) safe_exec "pkg: core toolchain" zypper install -y git curl wget jq python3 python3-pip ruby ;;
    esac
  fi

  if ! have pipx; then
    safe_exec "pipx bootstrap" python3 -m pip install --user --upgrade pipx
    export PATH="$HOME/.local/bin:$PATH"
  fi
}

# =============================================================================
#  Category installers
# =============================================================================

install_network() {
  cat_selected network || { mark_skip network; return; }
  printf '%s\n\n' "${BOLD}== Network recon & port scanning ==${RESET}"
  pkg nmap masscan zmap hping3 nping arp-scan netdiscover fping nbtscan p0f
  pkg_opt xprobe2 ettercap-text-only unicornscan
  gorelease "RustScan (deb)" "RustScan/RustScan" "amd64.deb" rustscan.deb
  if [[ -f "$BIN_DIR/rustscan.deb" ]]; then
    safe_exec "RustScan (dpkg)" dpkg -i "$BIN_DIR/rustscan.deb" && rm -f "$BIN_DIR/rustscan.deb"
  fi
  go_install "naabu"   "github.com/projectdiscovery/naabu/v2/cmd/naabu@latest" naabu
  go_install "mapcidr" "github.com/projectdiscovery/mapcidr/cmd/mapcidr@latest" mapcidr
}

install_dns() {
  cat_selected dns || { mark_skip dns; return; }
  printf '%s\n\n' "${BOLD}== DNS enumeration ==${RESET}"
  pkg dnsrecon dnsenum fierce dnstwist
  go_install "dnsx"       "github.com/projectdiscovery/dnsx/cmd/dnsx@latest"               dnsx
  go_install "tlsx"       "github.com/projectdiscovery/tlsx/cmd/tlsx@latest"               tlsx
  go_install "ShuffleDNS" "github.com/projectdiscovery/shuffledns/cmd/shuffledns@latest"   shuffledns
  clone_repo "MassDNS (clone)" "$GH/blechschmidt/massdns" massdns
  if [[ -d "$TOOLS_DIR/massdns" ]]; then
    if ( cd "$TOOLS_DIR/massdns" && make -j"$NPROC" ) >>"$LOG_FILE" 2>&1; then
      link_tool "$TOOLS_DIR/massdns/bin/massdns" massdns; mark_ok "MassDNS (build)"
    else
      mark_fail "MassDNS (build)"
    fi
  fi
  pip_install "dnsgen" dnsgen
}

install_subdomains() {
  cat_selected subdomains || { mark_skip subdomains; return; }
  printf '%s\n\n' "${BOLD}== Subdomain enumeration ==${RESET}"
  go_install "subfinder"   "github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest" subfinder
  go_install "assetfinder" "github.com/tomnomnom/assetfinder@latest"                       assetfinder
  go_install "httprobe"    "github.com/tomnomnom/httprobe@latest"                          httprobe
  gorelease "Findomain" "Findomain/Findomain" "findomain-linux" findomain
  clone_repo "Sublist3r" "$GH/aboul3la/Sublist3r" sublist3r
  [[ -f "$TOOLS_DIR/sublist3r/requirements.txt" ]] && \
    ( cd "$TOOLS_DIR/sublist3r" && python3 -m pip install --user -q -r requirements.txt ) >>"$LOG_FILE" 2>&1 \
      && { link_tool "$TOOLS_DIR/sublist3r/sublist3r.py" sublist3r; mark_ok "Sublist3r deps"; } \
      || mark_fail "Sublist3r deps"
  clone_repo "puredns" "$GH/d3mondev/puredns" puredns
  [[ -f "$TOOLS_DIR/puredns/puredns.py" ]] && link_tool "$TOOLS_DIR/puredns/puredns.py" puredns
  # Amass from latest GitHub release
  local tag arch tmpd
  tag="$(latest_tag owasp-amass/Amass)"
  if [[ -n "$tag" ]]; then
    arch="$(uname -m)"; case "$arch" in x86_64) arch=amd64;; aarch64|arm64) arch=arm64;; esac
    tmpd="$(mktemp -d)"
    if $CURL "$GH/owasp-amass/Amass/releases/download/${tag}/amass_Linux_${arch}.zip" -o "$tmpd/amass.zip" >>"$LOG_FILE" 2>&1 \
       && unzip -q "$tmpd/amass.zip" -d "$tmpd/x" >>"$LOG_FILE" 2>&1; then
      find "$tmpd/x" -type f -name amass -exec install -m755 {} "$BIN_DIR/amass" \; && mark_ok "Amass ${tag}" \
        || mark_fail "Amass ${tag}" "binary not found in zip"
    else
      mark_fail "Amass" "release download failed"
    fi
    rm -rf "$tmpd"
  else
    mark_fail "Amass" "could not resolve latest release"
  fi
}

install_osint() {
  cat_selected osint || { mark_skip osint; return; }
  printf '%s\n\n' "${BOLD}== OSINT & passive recon ==${RESET}"
  pkg_opt libimage-exiftool-perl exiftool
  clone_repo "theHarvester (clone)" "$GH/laramies/theHarvester" theHarvester
  venv_tool "theHarvester" theHarvester requirements.txt theHarvester
  clone_repo "recon-ng (clone)" "$GH/lanmaster53/recon-ng" recon-ng
  venv_tool "recon-ng" recon-ng REQUIREMENTS recon-ng
  clone_repo "SpiderFoot (clone)" "$GH/smicallef/spiderfoot" spiderfoot
  venv_tool "SpiderFoot" spiderfoot requirements.txt sf
  pip_install "Sherlock"  sherlock-project
  pip_install "Maigret"   maigret
  pip_install "holehe"    holehe
  pip_install "pagodo"    pagodo
  pip_install "gitfive"   gitfive
  pip_install "Shodan CLI" shodan
  pip_install "Censys CLI" censys
  gorelease "PhoneInfoga" "sundowndev/phoneinfoga" "phoneinfoga_linux_(x86_64|amd64)" phoneinfoga \
    || pip_install "PhoneInfoga (pip fallback)" phoneinfoga
  clone_repo "gitdorker" "$GH/obheda12/GitDorker" gitdorker
}

install_archive() {
  cat_selected archive || { mark_skip archive; return; }
  printf '%s\n\n' "${BOLD}== Historical data & crawling ==${RESET}"
  go_install "waybackurls" "github.com/tomnomnom/waybackurls@latest" waybackurls
  go_install "gau"         "github.com/lc/gau/v2/cmd/gau@latest"     gau
  go_install "katana"      "github.com/projectdiscovery/katana/cmd/katana@latest" katana
  go_install "gospider"    "github.com/jaeles-project/gospider@latest" gospider
  go_install "hakrawler"   "github.com/hakluke/hakrawler@latest"      hakrawler
  pip_install "waymore" waymore
}

install_webcontent() {
  cat_selected webcontent || { mark_skip webcontent; return; }
  printf '%s\n\n' "${BOLD}== Web content discovery & fuzzing ==${RESET}"
  pkg gobuster dirsearch wfuzz
  pkg_opt feroxbuster dotdotpwn dirb
  gorelease "ffuf" "ffuf/ffuf" "ffuf_.*linux_$(uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/')\\.tar\\.gz" ffuf
  gorelease "Arjun" "somdevme/Arjun" "arjun.*linux" arjun || pip_install "Arjun (pip fallback)" arjun
  gorelease "httpx" "projectdiscovery/httpx" "httpx_.*linux_amd64\\.zip" httpx \
    || go_install "httpx (go fallback)" "github.com/projectdiscovery/httpx/cmd/httpx@latest" httpx
  gorelease "cdncheck" "projectdiscovery/cdncheck" "cdncheck_.*linux_amd64\\.zip" cdncheck || true
  pip_install "ParamSpider" paramspider
  gorelease "kiterunner" "assetnote/kiterunner" "kiterunner.*linux.*amd64" kr || true
  have wafw00f || pip_install "wafw00f (pip)" wafw00f
  pkg_opt wafw00f
}

install_webvuln() {
  cat_selected webvuln || { mark_skip webvuln; return; }
  printf '%s\n\n' "${BOLD}== Web vulnerability scanning ==${RESET}"
  pkg nikto whatweb testssl.sh sslscan
  pkg_opt wpscan
  gorelease "nuclei" "projectdiscovery/nuclei" "nuclei_.*linux_amd64\\.zip" nuclei \
    || go_install "nuclei (go fallback)" "github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest" nuclei
  if ! have zap; then
    if $CURL https://raw.githubusercontent.com/zaproxy/zap-admin/master/zap_install.sh -o /tmp/zap_install.sh >>"$LOG_FILE" 2>&1; then
      safe_exec "OWASP ZAP" bash /tmp/zap_install.sh
    else
      mark_fail "OWASP ZAP" "installer download failed"
    fi
  else
    mark_ok "OWASP ZAP (already present)"
  fi
  pip_install "sslyze" sslyze
  gorelease "gowitness" "sensepost/gowitness" "gowitness.*linux.*amd64" gowitness || true
  gorelease "aquatone"  "michenriksen/aquatone" "aquatone_linux_amd64" aquatone || true
  pip_install "Retire.js (retire)" retire
}

install_webexploit() {
  cat_selected webexploit || { mark_skip webexploit; return; }
  printf '%s\n\n' "${BOLD}== Web exploitation ==${RESET}"
  pkg sqlmap commix
  clone_repo "XSStrike (clone)" "$GH/s0md3v/XSStrike" xsstrike
  [[ -f "$TOOLS_DIR/xsstrike/requirements.txt" ]] && venv_tool "XSStrike" xsstrike requirements.txt xsstrike
  go_install "dalfox" "github.com/hahwul/dalfox/v2@latest" dalfox
  pip_install "jwt_tool" jwt-tool || clone_repo "jwt_tool (clone)" "$GH/ticarpi/jwt_tool" jwt_tool
  clone_repo "Gopherus"  "$GH/tarunkant/Gopherus" gopherus
  clone_repo "smuggler"  "$GH/defparam/smuggler" smuggler
  clone_repo "corsy"     "$GH/s0md3v/Corsy" corsy
  clone_repo "graphql-cop"   "$GH/dolevf/graphql-cop" graphql-cop
  clone_repo "NoSQLMap"      "$GH/codingo/NoSQLMap" nosqlmap
  clone_repo "LFISuite"      "$GH/D35m0nd142/LFISuite" lfisuite
  clone_repo "BeEF (clone)"  "$GH/beefproject/beef" beef
  pip_install "graphw00f" graphw00f || true
  [[ -d "$TOOLS_DIR/beef" ]] && warn "BeEF: cd $TOOLS_DIR/beef && ./install to finish setup (Ruby-based)."
}

install_proxy() {
  cat_selected proxy || { mark_skip proxy; return; }
  printf '%s\n\n' "${BOLD}== Proxy / interception ==${RESET}"
  pip_install "mitmproxy" mitmproxy
  if [[ ! -f "$TOOLS_DIR/burpsuite_community.jar" ]]; then
    info "Downloading Burp Suite Community jar (large)…"
    if $CURL "https://portswigger-cdn.net/burp/releases/download?product=community&type=jar" \
         -o "$TOOLS_DIR/burpsuite_community.jar" >>"$LOG_FILE" 2>&1; then
      mark_ok "Burp Suite Community jar → $TOOLS_DIR (run: java -jar $TOOLS_DIR/burpsuite_community.jar)"
    else
      mark_fail "Burp Suite Community" "download failed — grab from portswigger.net"
    fi
  else
    mark_ok "Burp Suite Community (already present)"
  fi
  gorelease "Caido CLI" "caido/caido" "caido-cli.*linux" caido || true
  go_install "Proxify" "github.com/projectdiscovery/proxify/cmd/proxify@latest" proxify
}

install_networkattack() {
  cat_selected networkattack || { mark_skip networkattack; return; }
  printf '%s\n\n' "${BOLD}== Network attacks & MITM ==${RESET}"
  pkg wireshark tshark bettercap responder mitm6 dnschef stunnel4
  pkg_opt ettercap-text-only python3-scapy
  pkg_opt python3-impacket impacket-scripts
  pipx_force "Impacket (pipx)" impacket
  pipx_force "NetExec (pipx)" netexec
  gorelease "evilginx2" "kgretzky/evilginx2" "evilginx.*linux" evilginx2 || true
  clone_repo "Rogue-MySQL-Server" "$GH/Gifts/Rogue-MySql-Server" rogue-mysql-server
  clone_repo "dnscat2 (clone)" "$GH/iagox86/dnscat2" dnscat2
}

install_cracking() {
  cat_selected cracking || { mark_skip cracking; return; }
  printf '%s\n\n' "${BOLD}== Password attacks & cracking ==${RESET}"
  pkg hydra john hashcat ncrack medusa cewl crunch
  pkg_opt crowbar patator cupp hashid ophcrack-cli gpp-decrypt pipal hashcat-data
  pip_install "Name-That-Hash" name-that-hash
  clone_repo "mimikatz (clone)" "$GH/gentilkiwi/mimikatz" mimikatz
  if [[ -f "$WORDLIST_DIR/rockyou.txt.gz" && ! -f "$WORDLIST_DIR/rockyou.txt" ]]; then
    gunzip -k "$WORDLIST_DIR/rockyou.txt.gz" >>"$LOG_FILE" 2>&1 && mark_ok "rockyou.txt unpacked"
  fi
}

install_ad() {
  cat_selected ad || { mark_skip ad; return; }
  printf '%s\n\n' "${BOLD}== Active Directory & Windows assessment ==${RESET}"
  pkg enum4linux ldap-utils rpcclient snmp onesixtyone swaks smtp-user-enum samba-common-bin
  pkg_opt enum4linux-ng snmpcheck smbmap smbclient bloodhound
  have enum4linux-ng || pip_install "enum4linux-ng (pip)" enum4linux-ng
  ensure_ruby
  have evil-winrm || safe_exec "evil-winrm" gem install evil-winrm --no-document

  local W="$TOOLS_DIR/windows"
  mkdir -p "$W"
  info "Collecting Windows-side collectors into $W …"
  dl_win() { # dl_win <name> <url>
    $CURL -L -o "$W/$1" "$2" >>"$LOG_FILE" 2>&1 && mark_ok "windows/$1" || mark_fail "windows/$1"
  }
  dl_win "SharpHound.exe" "$GH/BloodHoundAD/SharpHound/master/SharpHound.exe"
  dl_win "PowerUp.ps1"    "https://raw.githubusercontent.com/PowerShellMafia/PowerSploit/master/Privesc/PowerUp.ps1"
  dl_win "PowerView.ps1"  "https://raw.githubusercontent.com/PowerShellMafia/PowerSploit/master/Recon/PowerView.ps1"
  gorelease "Rubeus.exe"     "GhostPack/Rubeus"   "Rubeus.exe"   Rubeus.exe "$W" || warn "Rubeus.exe: build from source (VS) if no release asset."
  gorelease "Seatbelt.exe"   "GhostPack/Seatbelt" "Seatbelt.exe" Seatbelt.exe "$W" || true
  gorelease "winPEASx64.exe" "peass-ng/PEASS-ng"  "winPEASx64.exe" winPEASx64.exe "$W"
  gorelease "winPEAS.bat"    "peass-ng/PEASS-ng"  "winPEAS.bat"    winPEAS.bat    "$W"
  gorelease "kerbrute"       "ropnop/kerbrute"    "kerbrute_linux_amd64" kerbrute
  clone_repo "PowerSploit (clone)" "$GH/PowerShellMafia/PowerSploit" powersploit
  clone_repo "PowerUpSQL (clone)"  "$GH/NetSPI/PowerUpSQL" powerupsql
  clone_repo "Nishang (clone)"     "$GH/samratashok/nishang" nishang
}

install_privesc() {
  cat_selected privesc || { mark_skip privesc; return; }
  printf '%s\n\n' "${BOLD}== Privilege escalation ==${RESET}"
  clone_repo "LinEnum"                     "$GH/rebootuser/LinEnum" LinEnum
  clone_repo "linux-exploit-suggester"     "$GH/mzet-/linux-exploit-suggester" linux-exploit-suggester
  clone_repo "linux-exploit-suggester-2"   "$GH/jondonas/linux-exploit-suggester-2" linux-exploit-suggester-2
  clone_repo "unix-privesc-check"          "$GH/pentestmonkey/unix-privesc-check" unix-privesc-check
  clone_repo "SUID3NUM"                    "$GH/Anon-Exploiter/SUID3NUM" suid3num
  clone_repo "BeRoot"                      "$GH/AlessandroZ/BeRoot" beroot
  clone_repo "Watson"                      "$GH/rasta-mouse/Watson" watson
  gorelease "traitor"  "liamg/traitor"           "traitor.*amd64" traitor
  gorelease "pspy64"   "DominicBreuker/pspy"     "pspy64"         pspy64
  gorelease "LinPEAS"  "peass-ng/PEASS-ng"       "linpeas.sh"     linpeas.sh
  [[ -f "$BIN_DIR/linpeas.sh" ]] && chmod +x "$BIN_DIR/linpeas.sh"
  link_tool "$TOOLS_DIR/LinEnum/LinEnum.sh" linenum.sh 2>/dev/null || true
  link_tool "$TOOLS_DIR/linux-exploit-suggester/linux-exploit-suggester.sh" les.sh 2>/dev/null || true
}

install_frameworks() {
  cat_selected frameworks || { mark_skip frameworks; return; }
  printf '%s\n\n' "${BOLD}== Exploitation frameworks & C2 ==${RESET}"
  pkg metasploit-framework || {
    info "Metasploit not in apt — using official omnibus installer (large)…"
    if $CURL https://raw.githubusercontent.com/rapid7/metasploit-omnibus/master/config/templates/metasploit-framework-wrappers/msfupdate.erb \
         -o /tmp/msfinstall >>"$LOG_FILE" 2>&1; then
      chmod +x /tmp/msfinstall
      safe_exec "Metasploit Framework" /tmp/msfinstall
    else
      mark_fail "Metasploit Framework" "installer download failed"
    fi
  }
  pkg_opt exploitdb
  if ! have searchsploit && [[ -x "$TOOLS_DIR/exploitdb/searchsploit" ]]; then
    ln -sf "$TOOLS_DIR/exploitdb/searchsploit" "$BIN_DIR/searchsploit"
  fi
  if ! have searchsploit; then
    clone_repo "exploit-database (clone)" "$GH/offensive-security/exploitdb" exploitdb
    [[ -x "$TOOLS_DIR/exploitdb/searchsploit" ]] && ln -sf "$TOOLS_DIR/exploitdb/searchsploit" "$BIN_DIR/searchsploit" \
      && mark_ok "searchsploit (via exploitdb clone)"
  fi
  clone_repo "Empire (clone)" "$GH/BC-SECURITY/Empire" empire
  gorelease "Starkiller" "BC-SECURITY/Starkiller" "starkiller.*AppImage" starkiller.AppImage || true
  if $CURL https://sliver.sh/install -o /tmp/sliver_install.sh >>"$LOG_FILE" 2>&1; then
    safe_exec "Sliver C2" bash /tmp/sliver_install.sh
  else
    mark_fail "Sliver C2"
  fi
  gorelease "Havoc client" "HavocFramework/Havoc" "havoc.*linux.*amd64" havoc || true
  clone_repo "Mythic (clone)"   "$GH/MythicMeta/Mythic" mythic
  clone_repo "Covenant (clone)" "$GH/cobbr/Covenant" covenant
  clone_repo "PoshC2 (clone)"   "$GH/nettitude/PoshC2" poshc2
  clone_repo "Merlin (clone)"   "$GH/Ne0nd0g/merlin" merlin
  clone_repo "Villain (clone)"  "$GH/t3l3machus/Villain" villain
  clone_repo "Koadic (clone)"   "$GH/Zer0-Day0/Koadic" koadic
  clone_repo "RouterSploit"     "$GH/threat9/routersploit" routersploit
}

install_payloads() {
  cat_selected payloads || { mark_skip payloads; return; }
  printf '%s\n\n' "${BOLD}== Payload generation & evasion ==${RESET}"
  have msfvenom || warn "msfvenom ships with Metasploit (frameworks category)."
  clone_repo "Veil (clone)" "$GH/Veil-Framework/Veil" veil
  [[ -f "$TOOLS_DIR/veil/config/setup.sh" ]] && warn "Veil: finish with $TOOLS_DIR/veil/config/setup.sh -s"
  clone_repo "Invoke-Obfuscation" "$GH/danielbohannon/Invoke-Obfuscation" invoke-obfuscation
  clone_repo "Ebowla" "$GH/Genetic-Malware/Ebowla" ebowla
  clone_repo "NimCryptor" "$GH/icyguider/NimCryptor" nimcryptor
  gorelease "Donut"     "TheWover/donut"    "donut.*linux"           donut || true
  gorelease "ScareCrow" "optiv/ScareCrow"   "scarecrow.*linux.*amd64" scarecrow || true
  pkg_opt upx-ucl upx
}

install_tunneling() {
  cat_selected tunneling || { mark_skip tunneling; return; }
  printf '%s\n\n' "${BOLD}== Tunneling & pivoting ==${RESET}"
  pkg proxychains4 sshuttle netcat-openbsd socat
  pkg_opt dnscat2 iodine ptunnel proxychains
  gorelease "chisel"             "jpillora/chisel"   "chisel.*linux_amd64"            chisel
  gorelease "ligolo-ng (agent)"  "nicocha30/ligolo-ng" "ligolo-ng_agent.*linux.*64"   ligolo-agent
  gorelease "ligolo-ng (proxy)"  "nicocha30/ligolo-ng" "ligolo-ng_proxy.*linux.*64"   ligolo-proxy
  gorelease "frpc"               "fatedier/frp"        "frp.*linux_amd64"             frpc || true
}

install_wireless() {
  cat_selected wireless || { mark_skip wireless; return; }
  printf '%s\n\n' "${BOLD}== Wireless ==${RESET}"
  pkg aircrack-ng reaver pixiewps mdk4
  pkg_opt bully airgeddon hostapd-wpe kismet
  clone_repo "Wifite2 (clone)" "$GH/derv82/wifite2" wifite2
  [[ -f "$TOOLS_DIR/wifite2/Wifite.py" ]] && { link_tool "$TOOLS_DIR/wifite2/Wifite.py" wifite2; }
  clone_repo "Fluxion (clone)"    "$GH/FluxionNetwork/fluxion" fluxion
  clone_repo "Wifiphisher (clone)" "$GH/wifiphisher/wifiphisher" wifiphisher
  clone_repo "EAPHammer (clone)"  "$GH/s0lst1c3/eaphammer" eaphammer
  if [[ $IS_WSL -eq 1 ]]; then
    warn "WSL: monitor mode needs USB Wi-Fi passthrough (usbipd-win) + a compatible adapter."
  fi
}

install_reversing() {
  cat_selected reversing || { mark_skip reversing; return; }
  printf '%s\n\n' "${BOLD}== Reverse engineering & binary exploitation ==${RESET}"
  pkg gdb radare2 binwalk checksec ropgadget upx-ucl nasm
  have ropper || pip_install "Ropper" ropper
  pip_install "pwntools" pwntools
  pip_install "angr" angr
  pip_install "z3-solver" z3-solver
  pip_install "capstone" capstone
  pip_install "keystone-engine" keystone-engine
  pip_install "unicorn" unicorn
  ensure_ruby && safe_exec "one_gadget (gem)" gem install one_gadget --no-document
  if [[ ! -d "$HOME/pwndbg" ]]; then
    if git clone --quiet --depth 1 "$GH/pwndbg/pwndbg" "$HOME/pwndbg" >>"$LOG_FILE" 2>&1 \
       && ( cd "$HOME/pwndbg" && ./setup.sh ) >>"$LOG_FILE" 2>&1; then
      mark_ok "pwndbg"
    else
      mark_fail "pwndbg"
    fi
  else
    mark_ok "pwndbg (present)"
  fi
  if [[ ! -d "$HOME/.gef" ]]; then
    if git clone --quiet --depth 1 "$GH/hugsy/gef" "$HOME/.gef" >>"$LOG_FILE" 2>&1; then
      echo "source ~/.gef/gef.py" > "$HOME/.gdbinit"; mark_ok "GEF"
    else
      mark_fail "GEF"
    fi
  else
    mark_ok "GEF (present)"
  fi
  # Ghidra from latest release (needs JDK)
  pkg_opt default-jdk
  if [[ ! -d "$TOOLS_DIR/ghidra" ]]; then
    local tag tmpd
    tag="$(latest_tag NationalSecurityAgency/ghidra)"
    if [[ -n "$tag" ]]; then
      tmpd="$(mktemp -d)"
      if $CURL -L "$GH/NationalSecurityAgency/ghidra/releases/download/${tag}/ghidra_${tag#v}_PUBLIC_$(date +%Y%m%d).zip" \
           -o "$tmpd/ghidra.zip" >>"$LOG_FILE" 2>&1 && unzip -q "$tmpd/ghidra.zip" -d "$tmpd/x" >>"$LOG_FILE" 2>&1; then
        mv "$tmpd/x/"ghidra_* "$TOOLS_DIR/ghidra" && ln -sf "$TOOLS_DIR/ghidra/ghidraRun" "$BIN_DIR/ghidra" && mark_ok "Ghidra ${tag}"
      else
        mark_fail "Ghidra" "release fetch failed — download from ghidra-sre.org"
      fi
      rm -rf "$tmpd"
    else
      mark_fail "Ghidra" "could not resolve latest release"
    fi
  else
    mark_ok "Ghidra (present)"
  fi
  gorelease "Cutter (AppImage)" "rizinorg/cutter" "cutter.*linux.*x86_64.*AppImage" cutter.AppImage || true
}

install_mobile() {
  cat_selected mobile || { mark_skip mobile; return; }
  printf '%s\n\n' "${BOLD}== Mobile ==${RESET}"
  pkg adb
  pkg_opt dex2jar
  pipx_force "MobSF" mobsf
  pip_install "Frida CLI (frida-tools)" frida-tools
  pip_install "objection" objection
  pip_install "drozer" drozer
  gorelease "apktool (jar)" "iBotPeaches/Apktool" "apktool_[0-9].*\\.jar" apktool.jar
  if [[ -f "$BIN_DIR/apktool.jar" && ! -f "$BIN_DIR/apktool" ]]; then
    cat > "$BIN_DIR/apktool" <<'WRAPPER'
#!/usr/bin/env bash
exec java -jar "$(dirname "$0")/apktool.jar" "$@"
WRAPPER
    chmod +x "$BIN_DIR/apktool"; mark_ok "apktool wrapper"
  fi
  gorelease "jadx" "skylot/jadx" "jadx-[0-9].*\\.zip" jadx || true
}

install_cloud() {
  cat_selected cloud || { mark_skip cloud; return; }
  printf '%s\n\n' "${BOLD}== Cloud & containers ==${RESET}"
  pip_install "Prowler" prowler
  pip_install "ScoutSuite" scoutsuite
  pip_install "Pacu" pacu
  pip_install "Cloudsplaining" cloudsplaining
  pip_install "cloud-enum" cloud-enum
  pip_install "checkov" checkov
  pip_install "kube-hunter" kube-hunter
  gorelease "CloudFox"  "BishopFox/cloudfox"    "cloudfox-linux-amd64"        cloudfox
  gorelease "trivy"     "aquasecurity/trivy"    "trivy.*linux.*64bit"         trivy
  gorelease "grype"     "anchore/grype"         "grype.*linux_amd64"          grype
  gorelease "syft"      "anchore/syft"          "syft.*linux_amd64"           syft
  gorelease "tfsec"     "aquasecurity/tfsec"    "tfsec-linux-amd64"           tfsec
  gorelease "kubeaudit" "Shopify/kubeaudit"     "kubeaudit.*linux_amd64"      kubeaudit || true
  gorelease "S3Scanner" "sa7mon/S3Scanner"      "s3scanner.*linux.*amd64"     s3scanner || true
}

install_wordlists() {
  cat_selected wordlists || { mark_skip wordlists; return; }
  printf '%s\n\n' "${BOLD}== Wordlists & payload collections ==${RESET}"
  pkg_opt seclists wordlists
  if [[ -f "$WORDLIST_DIR/rockyou.txt.gz" && ! -f "$WORDLIST_DIR/rockyou.txt" ]]; then
    gunzip -k "$WORDLIST_DIR/rockyou.txt.gz" >>"$LOG_FILE" 2>&1 && mark_ok "rockyou.txt unpacked"
  fi
  clone_repo "SecLists (mirror)"       "$GH/danielmiessler/SecLists" seclists
  clone_repo "PayloadsAllTheThings"    "$GH/swisskyrepo/PayloadsAllTheThings" payloads-all-the-things
  clone_repo "FuzzDB"                  "$GH/fuzzdb-project/fuzzdb" fuzzdb
  clone_repo "PayloadBox SQLi"         "$GH/payloadbox/sql-injection-payload-list" payloadbox-sqli
  clone_repo "PayloadBox XSS"          "$GH/payloadbox/xss-payload-list" payloadbox-xss
}

install_reporting() {
  cat_selected reporting || { mark_skip reporting; return; }
  printf '%s\n\n' "${BOLD}== Reporting & documentation ==${RESET}"
  clone_repo "PwnDoc (docker stack)"     "$GH/pwndoc/pwndoc" pwndoc
  clone_repo "Faraday (docker stack)"    "$GH/infobyte/faraday" faraday
  clone_repo "Dradis CE (docker stack)"  "$GH/dradis/dradis-ce" dradis-ce
  clone_repo "Ghostwriter (docker stack)" "$GH/GhostManager/Ghostwriter" ghostwriter
  pkg_opt cherrytree
  warn "PwnDoc/Faraday/Ghostwriter need Docker: cd <dir> && docker compose up -d"
}

# =============================================================================
#  Stage 2 — environment wiring
# =============================================================================
wire_environment() {
  printf '%s\n\n' "${BOLD}== Stage 2/3 — environment wiring ==${RESET}"
  local rc="$HOME/.bashrc"
  touch "$rc"
  if ! grep -q 'arsenal (pentest-tools)' "$rc"; then
    cat >> "$rc" <<EOF

# >>> arsenal (pentest-tools) >>>
export PATH="\$HOME/.local/bin:$GOPATH/bin:/usr/local/go/bin:\$PATH"
export PENTEST_TOOLS="$TOOLS_DIR"
export WORDLISTS="$WORDLIST_DIR"
# <<< arsenal <<<
EOF
    ok "PATH exports added to $rc"
  else
    ok "$rc already wired"
  fi
  ok "Tools dir:   $TOOLS_DIR"
  ok "Bin dir:     $BIN_DIR"
  ok "Wordlists:   $WORDLIST_DIR (+ $TOOLS_DIR/seclists)"
}

# =============================================================================
#  Stage 3 — report
# =============================================================================
final_report() {
  printf '\n'
  hr
  printf '%s\n' "${BOLD}Arsenal.sh — installation report${RESET}"
  hr
  printf '  %s successful installs\n' "${GREEN}${#SUCCESS_LIST[@]}${RESET}"
  printf '  %s failures\n'          "${RED}${#FAIL_LIST[@]}${RESET}"
  printf '  %s skipped\n'            "${YELLOW}${#SKIP_LIST[@]}${RESET}"
  if [[ ${#FAIL_LIST[@]} -gt 0 ]]; then
    printf '\n%s\n' "${BOLD}Failed items${RESET} (re-run 'bash install.sh' — it is idempotent — or inspect $LOG_FILE):"
    local f; for f in "${FAIL_LIST[@]}"; do printf '  %s %s\n' "${RED}✗${RESET}" "$f"; done
  fi
  printf '\n%s\n' "${BOLD}Next steps${RESET}"
  cat <<'EOF'
  1. Open a NEW shell (or: source ~/.bashrc)
  2. Verify:  nmap --version && ffuf -V && nuclei -version && sqlmap --version
  3. Wordlists:  /usr/share/wordlists  +  ~/pentest-tools/seclists
  4. Docs:       docs/ folder in this repo (one detailed file per category)
  5. Legal:      only test systems you own or are explicitly authorized to test.

Happy (legal) hacking.
EOF
  hr
}

usage() {
  cat <<'EOF'
Arsenal.sh — one-shot pentest toolkit installer (Linux + WSL)

Usage:
  sudo bash install.sh [options]

Options:
  --list                  List categories and exit
  -c, --categories A,B    Only install these categories (comma-separated)
  --no-update             Skip apt update/upgrade
  --no-packages           Skip the base system-package stage
  --tools-dir DIR         Where to put cloned tools (default: ~/pentest-tools)
  -h, --help              This help

Categories:
  base essentials network dns subdomains osint archive webcontent webvuln
  webexploit proxy networkattack cracking ad privesc frameworks payloads
  tunneling wireless reversing mobile cloud wordlists reporting
EOF
}

list_categories() {
  cat <<'EOF'
Category        What it installs
─────────────   ─────────────────────────────────────────────────────────────
base            compilers, python/go/node/ruby, jq, build libs… (essential)
network         nmap, masscan, rustscan, naabu, zmap, hping3, arp-scan…
dns             dnsrecon, dnsenum, dnsx, massdns, tlsx, fierce, dnstwist…
subdomains      subfinder, amass, assetfinder, findomain, sublist3r, puredns
osint           theHarvester, recon-ng, SpiderFoot, shodan, sherlock, holehe…
archive         waybackurls, gau, waymore, katana, gospider, hakrawler
webcontent      ffuf, gobuster, feroxbuster, arjun, httpx, wafw00f…
webvuln         nuclei, nikto, ZAP, wpscan, testssl.sh, sslyze, gowitness…
webexploit      sqlmap, xsstrike, dalfox, commix, jwt_tool, smuggler, BeEF…
proxy           burp suite (jar), mitmproxy, caido, proxify
networkattack   bettercap, responder, mitm6, impacket, netexec, evilginx2…
cracking        hydra, john, hashcat, ncrack, cewl, crunch, NTH, mimikatz…
ad              bloodhound, sharphound, rubeus, kerbrute, evil-winrm, nxc…
privesc         linpeas, winpeas, pspy, LinEnum, seatbelt, traitor, beroot…
frameworks      metasploit, searchsploit, empire, sliver, havoc, mythic…
payloads        veil, donut, scarecrow, invoke-obfuscation, upx…
tunneling       chisel, ligolo-ng, proxychains, sshuttle, socat, frp…
wireless        aircrack-ng, wifite2, reaver, kismet, fluxion, eaphammer…
reversing       ghidra, radare2, cutter, gdb+pwndbg/gef, pwntools, angr…
mobile          mobsf, frida, objection, apktool, jadx, drozer…
cloud           prowler, scoutsuite, pacu, trivy, grype, tfsec, cloudfox…
wordlists       SecLists, rockyou, PayloadsAllTheThings, FuzzDB, PayloadBox
reporting       pwndoc, faraday, dradis, ghostwriter (docker stacks)
EOF
}

# =============================================================================
#  Main
# =============================================================================
main() {
  local ORIG_ARGS=("$@")
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --list)          list_categories; exit 0 ;;
      --no-update)     DO_UPDATE=0 ;;
      --no-packages)   DO_PACKAGES=0 ;;
      --tools-dir)     TOOLS_DIR="${2:?--tools-dir needs a path}"; shift ;;
      -c|--categories) IFS=',' read -ra REQUESTED_CATS <<< "${2:?-c needs categories}"; shift ;;
      -h|--help)       usage; exit 0 ;;
      *) err "Unknown option: $1"; usage; exit 1 ;;
    esac
    shift
  done

  printf '%s\n' "${BOLD}${CYAN}"
  cat <<'BANNER'
     _    ____  ____  _____ _   _ _____ _        _
    / \  |  _ \/ ___|| ____| \ | |_   _| |      / \
   / _ \ | |_) \___ \|  _| |  \| | | | | |     / _ \
  / ___ \|  _ < ___) | |___| |\  | | | | |___ / ___ \
 /_/   \_\_| \_\____/|_____|_| \_| |_| |_____/_/   \_\
      one-shot pentest toolkit installer · Linux + WSL
BANNER
  printf '%s\n' "${RESET}"

  need_root "${ORIG_ARGS[@]}"
  detect_env

  [[ $DO_PACKAGES -eq 1 ]] && install_base

  install_network;      install_dns;        install_subdomains; install_osint
  install_archive;      install_webcontent; install_webvuln;    install_webexploit
  install_proxy;        install_networkattack; install_cracking; install_ad
  install_privesc;      install_frameworks; install_payloads;   install_tunneling
  install_wireless;     install_reversing;  install_mobile;     install_cloud
  install_wordlists;    install_reporting

  wire_environment
  final_report
}

main "$@"
