# Hostile Campus Playbook: Using Your $300 AWS Credit to Defeat WARP-Level Blocking

When a college network blocks **Cloudflare WARP** and commercial VPNs (Nord, Proton, Express, Surfshark, Mullvad, Psiphon), it means their firewall (typically **FortiGate**, **Palo Alto NGFW**, **Sophos XGS**, or **Cisco Firepower**) is enforcing **five specific rules**.

Understanding those five rules shows why your **$300 AWS credit** is the ultimate weapon against them.

---

## 1. The 5 Reasons Other VPNs & WARP Get Blocked — And How We Beat Every Single One

| What Campus Firewall Blocks | Why Commercial VPNs & WARP Die | How Your AWS Ghost Fleet Punches Straight Through |
| :--- | :--- | :--- |
| **Rule 1: Drop Outbound UDP** | Kills WireGuard, OpenVPN-UDP, Hysteria2, and Cloudflare WARP (`UDP 2408` & `MASQUE QUIC 443`). | Uses **pure TCP Port 443 HTTPS** (identical to opening Google Docs or Canvas). |
| **Rule 2: Block Known VPN Subnets & `Proxy Avoidance` Domains** | Kills WARP's `162.159.192.0/24` IPs, commercial VPN IP lists, and `*.workers.dev` SNIs. | Hides behind **Amazon CloudFront (`*.cloudfront.net`)** — the exact CDN serving **Canvas LMS**, **Coursera**, **Notion**, and **Slack**. Blocking CloudFront breaks university classes! |
| **Rule 3: Block `1.1.1.1` & Port `853` DNS-over-TLS** | Stalls VPN clients that hardcode `1.1.1.1` before connecting. | Uses local DHCP *only* to look up `dxxxx.cloudfront.net` (normal academic CDN lookup), then locks **100% of browsing DNS inside Quad9 (`9.9.9.9`) DoH** inside your encrypted AWS tunnel. |
| **Rule 4: Deep Packet Inspection (JA3/JA4 + SNI + ASN Mismatch)** | Catches OpenSSL/Go clients and naive REALITY servers spoofing `apple.com` from non-Apple IPs. | **Layer A (CloudFront)**: Real Amazon TLS 1.3 cert + Chrome `uTLS` + `TLS Fragmentation` (**your EC2 IP is 100% hidden!**).<br>**Layer B (AWS Direct REALITY)**: Your EC2 lives in Amazon's `AS16509` and camouflages as `docs.aws.amazon.com` (**zero ASN-to-SNI mismatch!**). |
| **Rule 5: Active Probing by Firewall Vendors** | Connects to suspect IPs to check if they speak proxy protocols. | Hitting your CloudFront URL or EC2 without your secret 96-bit path & UUID returns a clean `200 OK` static HTML asset page or real `docs.aws.amazon.com`. |

---

## 2. Stretch Your $300 AWS Credit Safely (~$6/Month, Zero Surprise Bills!)

AWS has a massive pricing advantage when you pair **EC2 + CloudFront**:
- **EC2-to-CloudFront Data Transfer is $0.00/GB (FREE!)**
- **CloudFront-to-Internet Always Free Tier gives you 1 TB (1,000 GB) EVERY MONTH FOR FREE** (+ 10,000,000 HTTPS requests/mo free)!
- A `t4g.small` (2 vCPU ARM64 Graviton, 2 GB RAM) costs **~$12/mo** (or `t4g.micro` costs **~$6/mo**), meaning **$300 covers 2+ years**!

### Step 0 (60 Seconds): Set a Safety Budget Alert First
1. Open **AWS Console → Billing and Cost Management → Budgets → Create budget**.
2. Choose **Monthly cost budget**, set **$15.00**, and enter your email so AWS alerts you immediately long before your $300 credit is ever dented.
3. **Important**: When creating CloudFront, select **"Do not enable security protections (WAF)"** — AWS WAF charges a flat $14/mo you do not need!

---

## 3. Exact 5-Minute AWS Deployment Steps

### Step 1: Launch EC2 (`Ubuntu 24.04 LTS`)
1. Go to **AWS Console → EC2 → Launch Instance**:
   - **Name**: `static-edge-node`
   - **OS**: `Ubuntu Server 24.04 LTS`
   - **Architecture**: `64-bit (Arm)` -> Instance type **`t4g.small`** (fast, cheap, high network burst)
   - **Key pair**: Create/select your `.pem` SSH key
   - **Network / Security Group**: Allow Inbound:
     - `SSH` (`TCP 22` — Your IP)
     - `HTTPS` (`TCP 443` — Anywhere `0.0.0.0/0`, for Direct REALITY Vision)
     - `Custom UDP` (`UDP 443` — Anywhere `0.0.0.0/0`, for Hysteria2 off-campus turbo)
     - `Custom TCP` (`TCP 8080` — Anywhere `0.0.0.0/0` or AWS Managed Prefix List `com.amazonaws.global.cloudfront.origin-facing`, for CloudFront Origin)
2. *(Recommended)* In **EC2 → Elastic IPs → Allocate Elastic IP** and **Associate** it with your instance (free while attached to a running instance, and lets you swap IPs in 3 seconds if ever needed!).

### Step 2: Run the 1-Command Ghost Fleet Installer on EC2
SSH into your Ubuntu instance and run:
```bash
sudo bash -c "$(curl -fsSL https://raw.githubusercontent.com/thatboringcoder/skynet-shield/main/server/aws-stealth/deploy-aws.sh)"
```
Copy your EC2's **Public IPv4 DNS** printed by the script (e.g., `ec2-54-210-12-34.compute-1.amazonaws.com`).

### Step 3: Put Invisible AWS CloudFront In Front of EC2 (1 Command in AWS CloudShell!)
Click the little **CloudShell terminal icon (`>_`)** in the top bar of your AWS Console and run:
```bash
curl -fsSL https://raw.githubusercontent.com/thatboringcoder/skynet-shield/main/server/aws-stealth/create-cloudfront.sh | bash -s -- <YOUR_EC2_PUBLIC_DNS>
```
*(It outputs your new `d1234abcdef.cloudfront.net` domain! Wait ~2 minutes for status `Deployed`.)*

### Step 4: Link CloudFront & Mint 1-Click Passes for Your Non-Technical Friends
Back in your EC2 SSH session, run:
```bash
sudo skynet-link-cloudfront d1234abcdef.cloudfront.net
sudo skynet-add-friend alice
sudo skynet-add-friend rohan
```
Send Alice her printed **`https://d1234abcdef.cloudfront.net/pass/<SECRET>/alice.txt`** link!
- Alice opens **Skynet Shield** -> taps **Activate Pass From Clipboard** -> taps the **green orb**.
- Her pass automatically loads **7 fallback disguises** (CloudFront 443 Chrome, CloudFront TLS-Fragmented Firefox, 2 Clean CloudFront Anycast IPs, 2 Direct AWS REALITY routes, and Hysteria2 QUIC).

---

## 4. What If Rogue Campus Security EVER Blocks Something? (3-Second Recovery)

- **Case A — DPI tightens on SNI or packet signatures**:
  - Your friends simply tap **"Still Blocked? Magic Fix"** on the Home screen — Skynet automatically turns on **TLS ClientHello TCP + Record Fragmentation** and switches to Clean CloudFront Anycast IPs.
  - Or you run `sudo skynet-rotate-disguise` on EC2 — every friend's app pulls the rotated WebSocket path & SNI automatically!
- **Case B — Campus IT manually blacklists your `d1234abcdef.cloudfront.net` hostname**:
  - Run `create-cloudfront.sh` in CloudShell again to mint a brand-new `d9999xyz.cloudfront.net` in 60 seconds, then run `sudo skynet-rotate-disguise d9999xyz.cloudfront.net` on EC2! Your EC2 server, data, and friend accounts stay untouched.
- **Case C — Campus IT blacklists your direct EC2 IP**:
  - CloudFront routes (`Priority 1–4`) **keep working anyway** because CloudFront hides your EC2 IP! And to refresh Direct REALITY too, allocate a new Elastic IP in AWS EC2 and run `sudo skynet-rotate-disguise`!
