# 20. Mobile

Android/iOS app security: static analysis of packages, dynamic instrumentation, traffic interception.
Installed by `install.sh` category `mobile`.

## Core tools

### MobSF `[CORE]`
Mobile Security Framework — automated static + dynamic analysis of APK/IPA/AAB. Web UI with scored findings.

```bash
mobsf                                    # web UI on http://127.0.0.1:8000
# upload the APK → manifest issues, hardcoded secrets, weak crypto, permissions
```
*Install:* pipx `mobsf`.

### Frida `[CORE]`
Dynamic instrumentation: inject JavaScript into running apps — bypass certificate pinning & root detection, hook methods, trace crypto.

```bash
frida-ps -U                              # list processes on USB device
frida -U -f com.target.app -l bypass-pinning.js
frida -U com.target.app                  # attach to running app
# inside REPL: Java.perform(() => { ... })
```
*Install:* pip `frida-tools` (device needs matching `frida-server`).

### objection `[CORE]`
Frida-based runtime exploration without writing JS — the "quick wins" layer over Frida.

```bash
objection -g com.target.app explore
# inside:
> android sslpinning disable
> android root disable
> env
> ios keychain dump
```
*Install:* pip `objection`.

### apktool `[CORE]`
Decode APK resources + smali, modify, rebuild, re-sign — for manifest edits, resource inspection, patching.

```bash
apktool d app.apk -o app-decoded
# edit AndroidManifest.xml / smali
apktool b app-decoded -o app-patched.apk
```
*Install:* GitHub release jar + wrapper → `apktool`.

### jadx `[CORE]`
Decompile APK/dex straight to (mostly readable) Java source — the daily driver for Android code review.

```bash
jadx-gui app.apk          # GUI
jadx -d out/ app.apk      # CLI decompile
grep -r "api" out/sources
```
*Install:* GitHub release zip → `jadx`.

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **dex2jar + JD-GUI** | dex → jar → Java viewer | apt `dex2jar`; older alternative to jadx |
| **drozer** | Android attack surface testing | exported components, intents, content providers: `run app.activity.info -a com.target.app` |
| **adb** | Android Debug Bridge | universal: `adb install app.apk`, `adb logcat`, `adb shell` |
| **frida-ios-dump** | Dump decrypted iOS apps | needs jailbroken device |
| **iMazing / libimobiledevice** | iOS device interaction | backups, apps, syslog |
| **Burp + mobile proxy** | Intercept app traffic | set device proxy + install Burp CA (pair with pinning bypass) |

## Standard Android engagement flow

```bash
adb install target.apk && adb shell pm list packages
mobsf                          # static triage first
jadx -d src/ target.apk        # source review: API keys, hardcoded URLs, crypto
objection -g com.target.app explore
  → sslpinning disable / root disable
# device proxy → Burp: capture API traffic, test like any web app (docs/06–09)
frida -U -f com.target.app -l hooks/custom.js   # deeper custom hooks
```
