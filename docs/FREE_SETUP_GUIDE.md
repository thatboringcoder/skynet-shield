# Skynet Shield — 100% Free Deployment & Campus Evasion Guide

This guide walks you through deploying your own private, zero-cost, untraceable VPN backend that defeats strict college/corporate firewalls (Fortinet, Sophos, Palo Alto, Cisco, Cyberoam, Meraki DPI).

---

## Option A (Fastest — Zero Credit Card, 3 Minutes): Cloudflare Workers Edge

Cloudflare Workers Free Tier gives you **100,000 requests/day forever** with **no credit card required**. Your traffic travels over standard **HTTPS / WebSocket Port 443** directly to Cloudflare's global edge, so college firewalls only see normal encrypted HTTPS traffic to Cloudflare.

### Steps:
1. Go to [dash.cloudflare.com](https://dash.cloudflare.com) and sign up for a free account.
2. In the left sidebar, click **Workers & Pages** → **Create** → **Create Worker** → click **Deploy**.
3. Click **Edit Code**, erase the placeholder code, and paste the full contents of [`server/cloudflare-worker/worker.js`](../server/cloudflare-worker/worker.js).
4. Generate a fresh private UUID inside the **Skynet Shield app → Free Setup tab** (or run `uuidgen`).
5. Replace `USER_ID` at the top of `worker.js` (or better: set an encrypted environment variable named `UUID` under **Worker Settings → Variables and Secrets**).
6. Click **Deploy**!
7. Open `https://<your-worker>.workers.dev/<YOUR_UUID>` in a browser (or enter your worker domain + UUID directly in **Skynet Shield → Free Setup**).
8. Copy the generated **`skynet://...`** Adaptive Bundle (it pre-loads **5 failover routes**: Port 443 Chrome uTLS, Port 8443 Firefox uTLS, Clean Cloudflare Edge IP `104.16.132.229` + TLS Fragmentation, Port 2053 Randomized uTLS, and Backup Edge IP Port 2083).

### What if campus Wi-Fi blocks `*.workers.dev`?
- **Easy Fix #1 (Free):** Tap **Blocked? Mutate Route** in Skynet Shield — Strategy #3 (`104.16.132.229`) connects by raw Cloudflare Anycast IP with `TLS Fragmentation`, bypassing `.workers.dev` DNS blocks!
- **Easy Fix #2 (Ultra Stealth):** Attach any free or cheap custom domain to your Cloudflare Worker under **Worker Settings → Domains & Routes → Custom Domain**.

---

## Option B (Maximum Stealth & Unlimited Bandwidth): Oracle Cloud Always Free VPS

**Oracle Cloud Infrastructure (OCI) Always Free** gives you up to **4 ARM OCPUs, 24 GB RAM, and 10 TB/month bandwidth — free forever**. (AWS Free Tier, GCP Free Tier, or any Ubuntu/Debian VPS also works identically.)

### Steps:
1. Create an **Ubuntu 24.04** (ARM64 or AMD64) VM instance.
2. In your Cloud Dashboard **Virtual Cloud Network → Security List / Firewall**, add **Ingress Rules** allowing:
   - **TCP 443** (VLESS + XTLS-REALITY Vision — primary untraceable protocol)
   - **UDP 443** (Hysteria2 + Salamander obfuscation — high-speed QUIC)
   - **TCP 8443** (VLESS + WebSocket + TLS — Cloudflare CDN-ready fallback)
3. SSH into your VPS and run our automated hardened multi-protocol installer:
   ```bash
   sudo bash -c "$(curl -fsSL https://raw.githubusercontent.com/thatboringcoder/skynet-shield/main/server/free-vps/deploy.sh)"
   ```
4. The script automatically:
   - Installs `sing-box` with TCP BBR congestion control
   - Generates X25519 REALITY keys, random UUID, randomized WebSocket API path, and Hysteria2 Salamander password + `https://www.microsoft.com` active-probe masquerade
   - Runs `sing-box` in a zero-log, read-only systemd sandbox (`ProtectSystem=strict`, `NoNewPrivileges=true`)
   - Prints a single **`skynet://...`** Adaptive Bundle URI!
5. Paste that **`skynet://...`** URI into **Skynet Shield → Routes → Import Link** on Windows, Linux, and Android.

---

## What To Do If College Security Starts Blocking Your Connection

Skynet Shield is built to adapt in **1 click**:

1. **Tap "Blocked? Mutate Route"** on the Home screen — immediately cycles to the next transport protocol/port/Clean IP, enables **TLS ClientHello Fragmentation**, and rotates the **uTLS browser fingerprint** (`Chrome` → `Firefox` → `Safari` → `Randomized`).
2. **Open "Mutation Lab"** to toggle specific countermeasures:
   - **TLS ClientHello Fragmentation**: Defeats stateful SNI DPI (Fortinet/Sophos/Cyberoam).
   - **Force TCP-Only Stealth**: Skips UDP/Hysteria2 when campus Wi-Fi drops all UDP.
   - **Switch Port**: Try `443`, `8443`, `2053`, `2083`, `2087`, `2096`.
   - **Rotate Camouflage SNI**: Switch between `www.microsoft.com`, `dl.google.com`, `www.apple.com`, `cdn.jsdelivr.net`.
3. **Run the 5-Stage Campus Firewall Probe** (**Probe tab**): Tells you *exactly* whether you hit a Captive Portal login page, DNS hijacking, UDP block, or SSL MITM firewall — with exact error codes and one-tap fixes.
