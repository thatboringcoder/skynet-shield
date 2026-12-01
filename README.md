# Skynet Shield

**An adaptive, zero-trace cross-platform VPN client (Windows, Linux, Android) engineered to withstand strict college/campus firewalls and Deep Packet Inspection (DPI) using 100% free open-source tools.**

---

## Key Capabilities

- **Adaptive Multi-Transport "Chameleon" Engine**: Automatically fails over across **VLESS + XTLS-REALITY (Vision)**, **VLESS + WebSocket + TLS (Cloudflare CDN / Clean Edge IPs)**, **Hysteria 2 + Salamander QUIC Obfuscation**, **Trojan**, **VMess**, and **Shadowsocks**.
- **Anti-DPI & Untraceable Security Hardening**:
  - **XTLS-Vision flow** eliminates TLS-in-TLS packet-size/timing signatures.
  - **uTLS Browser Fingerprint Impersonation** (`Chrome`, `Firefox`, `Safari`, `Edge`, `iOS`, `Randomized`).
  - **TLS ClientHello Record Fragmentation** defeats stateful SNI firewalls.
  - **Zero Plaintext DNS Leaks**: All DNS hijacked inside the encrypted tunnel via DNS-over-HTTPS (`1.1.1.1` / `9.9.9.9` DoH) with raw-IP DNS-over-TLS (`tls://1.1.1.1`) bootstrap.
  - **WebRTC/STUN & IPv6 Leak Guard** + **Zero-Trace Hygiene** (`chmod 600` runtime configs overwritten and wiped immediately on disconnect, offline bundled fonts, zero analytics).
- **Exact, Plain-English Error Diagnosis**: Translates cryptic `sing-box` / socket / TLS errors (`SKY-DPI-RST`, `SKY-FW-UDP`, `SKY-NET-302`, `SKY-DNS-BLK`, `SKY-OS-PERM`) into clear explanations with **1-tap automated fix buttons** + expandable raw engine logs.
- **1-Tap Panic Mutation & Mutation Lab**: Instantly cycle routes, enable TLS fragmentation, switch ports (`443`, `8443`, `2053`, `2083`, `2096`), or change camouflage SNIs when blocked.
- **5-Stage Live Campus Firewall Prober**: Detects Captive Portals, DNS poisoning, port blocking, SSL MITM inspection, and real node latency.
- **Cyber-Minimal Obsidian UI**: 60fps custom `OrbitalShield` animations, cubic-Bezier live speed sparkline, and offline-bundled **Space Grotesk + JetBrains Mono** typography.

---

## Repository Layout

| Path | Description |
| :--- | :--- |
| `app/` | Cross-platform Flutter client (Windows, Linux, Android + native Kotlin `SkynetVpnService`) |
| `server/cloudflare-worker/` | 100% Free Zero-VPS Cloudflare Worker VLESS-WS edge tunnel (no credit card!) |
| `server/free-vps/deploy.sh` | Automated hardened multi-protocol installer for Oracle Cloud Always Free / AWS / GCP |
| `core/scripts/fetch_singbox.sh` | Official `sing-box` binary fetcher for Linux, Windows, and Android packaging |
| `docs/FREE_SETUP_GUIDE.md` | Complete step-by-step free backend deployment & campus evasion guide |
| `.github/workflows/build-releases.yml` | Free GitHub Actions CI/CD building Windows `.zip`, Linux `.tar.gz`, and Android `.apk` |

---

## Quick Start

1. **Get the App**:
   - Push to GitHub to let `.github/workflows/build-releases.yml` automatically build ready-to-run **Windows**, **Linux**, and **Android APK** artifacts with `sing-box` pre-bundled, **or** build locally:
     ```bash
     cd app
     flutter pub get
     flutter run -d linux    # or -d windows / -d android
     ```
2. **Deploy Your Free Backend (3 Minutes)**:
   - Follow [`docs/FREE_SETUP_GUIDE.md`](docs/FREE_SETUP_GUIDE.md) or use the built-in **Free Setup** tab inside Skynet Shield.
3. **Engage Shield**:
   - Paste your `skynet://` adaptive bundle (or any `vless://`, `trojan://`, `hysteria2://`, `vmess://`, `ss://` URI) and tap the **Orbital Shield**!
