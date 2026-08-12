# 19. Reverse Engineering & Binary Exploitation

Understand closed-source binaries, find vulns in native code, write exploits.
Installed by `install.sh` category `reversing`.

## Core tools

### Ghidra `[CORE]`
NSA's free decompiler/disassembler — the IDA Pro alternative. Headless mode included for automation.

```bash
ghidra                                          # GUI launcher
analyzeHeadless proj_dir MyProj -import binary -postScript ExportStrings.py
```
*Install:* GitHub release zip → `~/pentest-tools/ghidra` (needs JDK, installed automatically).

### radare2 + Cutter `[CORE]`
Terminal RE framework + its Qt GUI. Scriptable, everywhere, fast.

```bash
r2 binary
> aaa                     # analyze all
> afl                     # function list
> s main; pdf             # disassemble main
> izz | grep -i pass      # strings
```
```bash
cutter.AppImage           # GUI
```
*Install:* apt `radare2` + Cutter AppImage.

### GDB + pwndbg/gef/peda `[CORE]`
Debugging with exploit-dev superpowers: heap state, ROP helpers, context views.

```bash
gdb ./vuln                # pwndbg or gef loads from ~/.gdbinit
pwndbg> checksec
pwndbg> cyclic 200        # find offset
pwndbg> cyclic -l 0x6161616b
pwndbg> rop               # gadget search
```
*Install:* apt `gdb` + pwndbg & GEF installed into `$HOME` (gef wired via `~/.gdbinit`; use `~/.pwndbg-init` style switch as needed).

### pwntools `[CORE]`
The Python exploit-development library: remote connections, ELF parsing, ROP chain building, shellcraft.

```python
from pwn import *
p = remote('10.10.10.10', 9999)
elf = ELF('./vuln')
rop = ROP(elf)
rop.call('win')
p.sendline(cyclic(100) + rop.chain())
```
*Install:* pip `pwntools`.

### binwalk `[CORE]`
Firmware analysis & file-system extraction — embedded/IoT work starts here.

```bash
binwalk firmware.bin
binwalk -e firmware.bin          # extract
binwalk -E suspicious.png        # entropy plot (hidden data)
```
*Install:* apt `binwalk`.

## Core utilities

| Tool | Purpose | Notes |
|---|---|---|
| **objdump / strings / xxd / file** | First-look binary utilities | apt (base) |
| **checksec** | Binary security properties (NX, PIE, canaries, RELRO) | apt `checksec` |
| **ROPgadget / ropper** | ROP gadget finders | apt + pip |
| **one_gadget** | Find single-call RCE gadgets in libc | `one_gadget /lib/x86_64-linux-gnu/libc.so.6` (gem) |
| **UPX** | Pack/unpack binaries | apt |

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **IDA Pro** (commercial) | Industry-standard disassembler | licensed |
| **x64dbg / x32dbg** | Windows user-mode debugger | run on Windows targets |
| **Immunity Debugger + mona.py** | Classic Windows exploit dev | |
| **OllyDbg** | Legacy Windows debugger | |
| **dnSpy** | .NET decompile/debug | pairs with mobile/Windows work |
| **angr** | Symbolic execution | auto-solve CTF constraints: pip |
| **z3** | SMT solver | pip `z3-solver` |
| **capstone / keystone / unicorn** | Disassemble / assemble / emulate libraries | pip — build custom tooling |
| **retdec** | Cloud decompiler | web API |

## Typical workflow

```bash
file binary && checksec binary
strings binary | less
r2 -A binary -c 'afl; s main; pdf'      # quick static view
gdb ./binary                             # dynamic analysis with pwndbg/gef
binwalk -e firmware.bin                  # if IoT target
# exploit dev: pwntools template → cyclic offset → ROP → shell
```
