# Skynet Shield — Host-Once, Zero-Skill Friend Playbook (100% Free)

Since **you** are the technical host and your **end users are non-technical students**, Skynet Shield separates **Operator Mode** (your admin controls) from **Simple Mode** (what your friends see).

### What Your Non-Technical Friends Do (Literally 2 Taps):
1. Install **Skynet Shield** (Windows `.zip`, Linux `.tar.gz`, or Android `.apk`).
2. Copy the **Access Pass link** you sent them on Signal/WhatsApp -> tap **"Activate Pass From Clipboard"** -> tap the **glowing green orb**.
   - They never see UUIDs, ports, configs, or terminal commands.
   - If campus IT blocks a port later, **you** update your Worker/VPS once and **their apps automatically pull the new disguise**, or they tap **"Still Blocked? Magic Fix"**!

---

## Step-by-Step Hosting Playbook (Safe, Private & $0)

### Tier 1 (3 Minutes, No Credit Card): Multi-User Cloudflare Worker Fleet
1. Sign up free at [dash.cloudflare.com](https://dash.cloudflare.com) -> **Workers & Pages** -> **Create Worker** -> **Edit Code**.
2. Paste all of [`server/cloudflare-worker/worker.js`](../server/cloudflare-worker/worker.js) and click **Deploy**.
3. Open **Skynet Shield** on your device -> **Style & Prefs** -> turn on **Host / Operator Mode** -> open the **Host Admin** tab.
4. Click **Copy ALLOWED_UUIDS** (pre-generates isolated tokens for You + Friends) -> in Cloudflare Dashboard open **Worker Settings -> Variables and Secrets** -> add a **Secret** named `ALLOWED_UUIDS` with that list.
5. *(Recommended Pro-Tip against strict campus blocks)*: Add a cheap/free custom domain under **Worker Settings -> Domains & Routes -> Custom Domain** (many campus firewalls block `*.workers.dev` eventually, whereas a custom domain behind Cloudflare HTTPS looks identical to a normal website!).
6. Enter your Worker domain in **Host Admin** -> click the **Share** icon next to `Friend #1`, `Friend #2`, etc., and DM each friend their personal auto-updating pass (`https://<your-domain>/<FRIEND_UUID>/bundle`).
   - **Instant Revoke**: If Friend #2's phone gets inspected or their link leaks, delete *only* Friend #2's UUID from `ALLOWED_UUIDS` in Cloudflare — everyone else stays connected!

---

### Tier 2 (Maximum Speed + 10 TB/Month Free Forever): Abuse-Safe Oracle Cloud Always Free VPS
Oracle Cloud Always Free gives you **4 ARM CPUs, 24 GB RAM, and 10 TB/month outbound bandwidth for $0 forever**, running **VLESS + XTLS-REALITY (TCP 443)** + **Hysteria2 Salamander (UDP 443)** + **WS-TLS (8443)** simultaneously.

#### Built-in Host Liability Protection:
Because the VPS runs under *your* cloud account, [`server/free-vps/deploy.sh`](../server/free-vps/deploy.sh) automatically configures `sing-box` to:
- **Block all BitTorrent / P2P traffic** (`protocol: bittorrent -> reject`) so a friend leaving a torrent client open can **never** trigger a DMCA/copyright strike on your account.
- **Block SMTP spam ports** (`25, 465, 587 -> reject`) and **private LAN scanning** (`ip_is_private -> reject`).
- **Write ZERO connection/IP logs** (`level: error`, sandboxed read-only systemd service).

#### Deploy in 1 Command:
1. Create an **Ubuntu 24.04** VM on Oracle Cloud Always Free and allow inbound **TCP 443**, **UDP 443**, and **TCP 8443** in your Cloud Security List.
2. SSH in and run:
   ```bash
   sudo bash -c "$(curl -fsSL https://raw.githubusercontent.com/thatboringcoder/skynet-shield/main/server/free-vps/deploy.sh)"
   ```
3. Mint an isolated, revocable 1-click pass for any friend anytime:
   ```bash
   sudo skynet-add-friend alice
   ```
   Send Alice the printed `skynet://...` pass!
