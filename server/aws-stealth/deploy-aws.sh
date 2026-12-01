#!/usr/bin/env bash
# ==============================================================================
# Skynet Shield — AWS $300 Credit "Ghost Fleet" Installer (Hostile Campus Edition)
# Target OS: Ubuntu 24.04 LTS on AWS EC2 (t4g.small / t4g.micro ARM64 or t3.small AMD64)
#
# Engineered specifically for hostile networks where Cloudflare WARP, WireGuard,
# OpenVPN, and commercial VPNs are actively blocked by NGFW DPI.
#
# Deploys 3 simultaneous stealth layers with ZERO port conflict:
#   Layer 1 (INVISIBLE IP): AWS CloudFront CDN -> Nginx (:8080) -> sing-box WS
#           - Student connects to dxxxxxx.cloudfront.net:443 (TCP 443 TLS 1.3)
#           - Campus firewall NEVER sees your EC2 IP! Looks identical to Canvas LMS!
#           - EC2 -> CloudFront bandwidth is $0.00/GB + 1 TB/mo CloudFront Free Tier!
#   Layer 2 (ZERO ASN-SNI MISMATCH): Direct VLESS + XTLS-REALITY Vision (:443 TCP)
#           - Uses SNI `docs.aws.amazon.com` on genuine Amazon AS16509 IP!
#   Layer 3 (TURBO QUIC): Hysteria2 + Salamander (:443 UDP, auto-skipped if UDP blocked)
#
# Includes Host Liability Protection (blocks BitTorrent/DMCA, SMTP spam, LAN scans)
# and installs 3 1-command admin tools:
#   - sudo skynet-link-cloudfront <dxxxx.cloudfront.net>
#   - sudo skynet-add-friend <friend_name>
#   - sudo skynet-rotate-disguise [new_cloudfront_domain]
# ==============================================================================
set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'; YELLOW='\033[1;33m'; NC='\033[0m'
log()  { echo -e "${CYAN}[SKYNET-AWS]${NC} $*"; }
ok()   { echo -e "${GREEN}[    OK    ]${NC} $*"; }
err()  { echo -e "${RED}[   FAIL   ]${NC} $*" >&2; exit 1; }

[[ $EUID -ne 0 ]] && err "Run as root: sudo bash deploy-aws.sh"

# ASN-matched AWS SNI so AS16509 IP + AWS TLS 1.3 SNI have ZERO mismatch!
REALITY_SNI="${REALITY_SNI:-docs.aws.amazon.com}"
CF_DOMAIN="${CF_DOMAIN:-}"

log "Installing dependencies (nginx, jq, curl, openssl)..."
apt-get update -qq
apt-get install -y -qq curl jq openssl ca-certificates tar gzip nginx >/dev/null

# Enable TCP BBR congestion control for smooth low-latency streaming on congested dorm Wi-Fi
log "Enabling TCP BBR congestion control..."
cat >/etc/sysctl.d/99-skynet-bbr.conf <<'EOF'
net.core.default_qdisc=fq
net.ipv4.tcp_congestion_control=bbr
net.core.rmem_max=16777216
net.core.wmem_max=16777216
EOF
sysctl --system >/dev/null 2>&1 || true

# Detect CPU architecture (supports AWS Graviton ARM64 t4g.* and x86_64 t3.*)
ARCH=$(uname -m)
case "$ARCH" in
  x86_64|amd64)  SB_ARCH="amd64" ;;
  aarch64|arm64) SB_ARCH="arm64" ;;
  *) err "Unsupported architecture: $ARCH" ;;
esac

SB_VERSION="1.14.6"
log "Installing official sing-box v${SB_VERSION} (${SB_ARCH})..."
SB_URL="https://github.com/SagerNet/sing-box/releases/download/v${SB_VERSION}/sing-box-${SB_VERSION}-linux-${SB_ARCH}.tar.gz"
TMP_DIR=$(mktemp -d)
curl -fsSL "$SB_URL" -o "$TMP_DIR/sing-box.tar.gz"
tar -xzf "$TMP_DIR/sing-box.tar.gz" -C "$TMP_DIR"
install -m 755 "$TMP_DIR/sing-box-${SB_VERSION}-linux-${SB_ARCH}/sing-box" /usr/local/bin/sing-box
rm -rf "$TMP_DIR"
ok "Installed sing-box v${SB_VERSION}"

# Discover EC2 Public IPv4 & Public Hostname (supports IMDSv2 + fallback)
IMDS_TOKEN=$(curl -sS -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 60" --max-time 2 || true)
if [[ -n "$IMDS_TOKEN" ]]; then
  SERVER_IP=$(curl -sS -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" http://169.254.169.254/latest/meta-data/public-ipv4 --max-time 2 || true)
  EC2_PUBLIC_DNS=$(curl -sS -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" http://169.254.169.254/latest/meta-data/public-hostname --max-time 2 || true)
else
  SERVER_IP=""
  EC2_PUBLIC_DNS=""
fi
[[ -z "$SERVER_IP" ]] && SERVER_IP=$(curl -4 -fsSL https://checkip.amazonaws.com | tr -d '[:space:]')
[[ -z "$EC2_PUBLIC_DNS" ]] && EC2_PUBLIC_DNS="ec2-${SERVER_IP//./-}.compute-1.amazonaws.com"
ok "Detected AWS Public IP: ${SERVER_IP} (${EC2_PUBLIC_DNS})"

# Generate cryptographic secrets
ADMIN_UUID=$(/usr/local/bin/sing-box generate uuid)
KEYPAIR=$(/usr/local/bin/sing-box generate reality-keypair)
PRIVATE_KEY=$(echo "$KEYPAIR" | awk '/PrivateKey/{print $2}')
PUBLIC_KEY=$(echo "$KEYPAIR" | awk '/PublicKey/{print $2}')
SHORT_ID=$(openssl rand -hex 8)
HY2_PASSWORD=$(openssl rand -hex 16)
HY2_OBFS_PASS=$(openssl rand -hex 12)
WS_PATH="/assets/v3/telemetry-$(openssl rand -hex 8)"
PASS_SECRET=$(openssl rand -hex 12)

mkdir -p /etc/skynet-shield/certs /var/www/skynet-decoy /var/www/skynet-passes
chmod 755 /var/www/skynet-decoy /var/www/skynet-passes

# Self-signed cert for Hysteria2 UDP 443
openssl req -x509 -nodes -newkey ec:<(openssl ecparam -name prime256v1) \
  -keyout /etc/skynet-shield/certs/server.key \
  -out /etc/skynet-shield/certs/server.crt \
  -subj "/CN=${REALITY_SNI}" -days 3650 2>/dev/null
chmod 600 /etc/skynet-shield/certs/server.key

# Realistic academic static asset mirror decoy page (defeats firewall active probing)
cat >/var/www/skynet-decoy/index.html <<'HTML_EOF'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>CloudStatic Edge Distribution Node</title>
  <style>
    body{font-family:system-ui,-apple-system,sans-serif;background:#f8fafc;color:#334155;max-width:640px;margin:80px auto;padding:0 24px;line-height:1.6}
    .box{background:#fff;border:1px solid #e2e8f0;border-radius:10px;padding:24px}
    h1{font-size:18px;margin:0 0 8px;color:#0f172a}
    p{margin:0;font-size:14px}
  </style>
</head>
<body>
  <div class="box">
    <h1>Static Content Delivery Origin — Healthy</h1>
    <p>HTTP/1.1 200 OK • Upstream object cache synchronized. Direct directory indexing is disabled.</p>
  </div>
</body>
</html>
HTML_EOF

# Configure Nginx on Port 8080 as CloudFront Origin (WebSocket router + Auto-Sync Pass server + Decoy)
cat >/etc/nginx/sites-available/skynet-origin.conf <<EOF
server {
    listen 8080 default_server;
    listen [::]:8080 default_server;
    server_name _;
    server_tokens off;

    root /var/www/skynet-decoy;
    index index.html;

    # Live Auto-Updating Friend Access Passes (protected by 96-bit secret path)
    location /pass/${PASS_SECRET}/ {
        alias /var/www/skynet-passes/;
        default_type text/plain;
        add_header Cache-Control "no-store, no-cache, must-revalidate";
    }

    # Stealth VLESS WebSocket tunnel forwarded from AWS CloudFront (Port 443 TLS 1.3)
    location ${WS_PATH} {
        if (\$http_upgrade != "websocket") {
            return 404;
        }
        proxy_redirect off;
        proxy_pass http://127.0.0.1:10080;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host \$host;
        proxy_read_timeout 86400s;
        proxy_send_timeout 86400s;
    }

    location / {
        try_files \$uri \$uri/ /index.html;
    }
}
EOF
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/skynet-origin.conf /etc/nginx/sites-enabled/skynet-origin.conf
nginx -t && systemctl enable --now nginx && systemctl reload nginx

# Write hardened multi-user, abuse-safe sing-box server configuration
cat >/etc/skynet-shield/config.json <<EOF
{
  "log": {
    "level": "error",
    "timestamp": false
  },
  "inbounds": [
    {
      "type": "vless",
      "tag": "vless-ws-cloudfront",
      "listen": "127.0.0.1",
      "listen_port": 10080,
      "users": [
        {
          "name": "admin",
          "uuid": "${ADMIN_UUID}"
        }
      ],
      "transport": {
        "type": "ws",
        "path": "${WS_PATH}",
        "max_early_data": 2048,
        "early_data_header_name": "Sec-WebSocket-Protocol"
      }
    },
    {
      "type": "vless",
      "tag": "vless-reality-443",
      "listen": "::",
      "listen_port": 443,
      "users": [
        {
          "name": "admin",
          "uuid": "${ADMIN_UUID}",
          "flow": "xtls-rprx-vision"
        }
      ],
      "tls": {
        "enabled": true,
        "server_name": "${REALITY_SNI}",
        "reality": {
          "enabled": true,
          "handshake": {
            "server": "${REALITY_SNI}",
            "server_port": 443
          },
          "private_key": "${PRIVATE_KEY}",
          "short_id": ["${SHORT_ID}"]
        }
      }
    },
    {
      "type": "hysteria2",
      "tag": "hysteria2-udp-443",
      "listen": "::",
      "listen_port": 443,
      "users": [
        {
          "name": "admin",
          "password": "${HY2_PASSWORD}"
        }
      ],
      "obfs": {
        "type": "salamander",
        "password": "${HY2_OBFS_PASS}"
      },
      "masquerade": "https://${REALITY_SNI}",
      "tls": {
        "enabled": true,
        "certificate_path": "/etc/skynet-shield/certs/server.crt",
        "key_path": "/etc/skynet-shield/certs/server.key"
      }
    }
  ],
  "outbounds": [
    {
      "type": "direct",
      "tag": "direct"
    }
  ],
  "route": {
    "rules": [
      {
        "action": "sniff"
      },
      {
        "protocol": "bittorrent",
        "action": "reject"
      },
      {
        "port": [25, 465, 587],
        "action": "reject"
      },
      {
        "ip_is_private": true,
        "action": "reject"
      }
    ],
    "final": "direct"
  }
}
EOF
chmod 600 /etc/skynet-shield/config.json
/usr/local/bin/sing-box check -c /etc/skynet-shield/config.json || err "sing-box validation failed"

# Sandboxed zero-log systemd service
cat >/etc/systemd/system/skynet-shield.service <<'EOF'
[Unit]
Description=Skynet Shield AWS Ghost Server (sing-box)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/local/bin/sing-box run -c /etc/skynet-shield/config.json
Restart=on-failure
RestartSec=3s
LimitNOFILE=1048576
NoNewPrivileges=true
ProtectSystem=strict
PrivateTmp=true
ProtectHome=true
ReadOnlyPaths=/etc/skynet-shield

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now skynet-shield.service

# Save host metadata + user registry
cat >/etc/skynet-shield/aws-meta.env <<EOF
SERVER_IP="${SERVER_IP}"
EC2_PUBLIC_DNS="${EC2_PUBLIC_DNS}"
CF_DOMAIN="${CF_DOMAIN}"
REALITY_SNI="${REALITY_SNI}"
PUBLIC_KEY="${PUBLIC_KEY}"
SHORT_ID="${SHORT_ID}"
WS_PATH="${WS_PATH}"
PASS_SECRET="${PASS_SECRET}"
HY2_OBFS_PASS="${HY2_OBFS_PASS}"
EOF
chmod 600 /etc/skynet-shield/aws-meta.env

cat >/etc/skynet-shield/users.json <<EOF
[
  {
    "name": "admin",
    "uuid": "${ADMIN_UUID}",
    "hy2Password": "${HY2_PASSWORD}"
  }
]
EOF
chmod 600 /etc/skynet-shield/users.json

# Helper script to rebuild all friend pass files whenever CloudFront domain or IP rotates!
cat >/usr/local/bin/skynet-rebuild-passes <<'REBUILD_EOF'
#!/usr/bin/env bash
set -euo pipefail
source /etc/skynet-shield/aws-meta.env

USERS_COUNT=$(jq 'length' /etc/skynet-shield/users.json)
for (( i=0; i<USERS_COUNT; i++ )); do
  UNAME=$(jq -r ".[$i].name" /etc/skynet-shield/users.json)
  UUUID=$(jq -r ".[$i].uuid" /etc/skynet-shield/users.json)
  UHY2=$(jq -r ".[$i].hy2Password" /etc/skynet-shield/users.json)

  if [[ -n "${CF_DOMAIN}" ]]; then
    SUB_URL="https://${CF_DOMAIN}/pass/${PASS_SECRET}/${UNAME}.txt"
    BUNDLE=$(jq -nc \
      --arg name "Skynet Ghost (${UNAME})" \
      --arg sub "$SUB_URL" \
      --arg cf "$CF_DOMAIN" \
      --arg wspath "${WS_PATH}?ed=2048" \
      --arg ip "$SERVER_IP" \
      --arg uuid "$UUUID" \
      --arg sni "$REALITY_SNI" \
      --arg pbk "$PUBLIC_KEY" \
      --arg sid "$SHORT_ID" \
      --arg hy2 "$UHY2" \
      --arg hy2obfs "$HY2_OBFS_PASS" \
      '{
        v: 1,
        name: $name,
        provider: "AWS CloudFront + REALITY Stealth",
        adaptive: true,
        subUrl: $sub,
        strategies: [
          {id:"cf-primary",label:"CloudFront HTTPS 443 • Server IP Hidden (Chrome)",protocol:"vless",address:$cf,port:443,uuid:$uuid,transport:"ws",path:$wspath,hostHeader:$cf,sni:$cf,tls:true,fingerprint:"chrome",tlsFragment:false,priority:1},
          {id:"cf-frag-ff",label:"CloudFront Anti-DPI Fragment • Firefox",protocol:"vless",address:$cf,port:443,uuid:$uuid,transport:"ws",path:$wspath,hostHeader:$cf,sni:$cf,tls:true,fingerprint:"firefox",tlsFragment:true,priority:2},
          {id:"cf-anycast1",label:"CloudFront Clean Anycast IP #1 • Anti-DNS-Block",protocol:"vless",address:"13.224.163.50",port:443,uuid:$uuid,transport:"ws",path:$wspath,hostHeader:$cf,sni:$cf,tls:true,fingerprint:"safari",tlsFragment:true,priority:3},
          {id:"cf-anycast2",label:"CloudFront Clean Anycast IP #2 • Randomized uTLS",protocol:"vless",address:"18.160.41.80",port:443,uuid:$uuid,transport:"ws",path:$wspath,hostHeader:$cf,sni:$cf,tls:true,fingerprint:"randomized",tlsFragment:true,priority:4},
          {id:"aws-reality",label:"AWS Direct REALITY Vision • Zero ASN Mismatch",protocol:"vless",address:$ip,port:443,uuid:$uuid,flow:"xtls-rprx-vision",transport:"tcp",sni:$sni,tls:true,reality:true,publicKey:$pbk,shortId:$sid,fingerprint:"chrome",tlsFragment:false,priority:5},
          {id:"aws-reality-frag",label:"AWS Direct REALITY • Fragmented Stealth",protocol:"vless",address:$ip,port:443,uuid:$uuid,flow:"xtls-rprx-vision",transport:"tcp",sni:$sni,tls:true,reality:true,publicKey:$pbk,shortId:$sid,fingerprint:"firefox",tlsFragment:true,priority:6},
          {id:"aws-hy2",label:"Turbo QUIC • Hysteria2 (Off-Campus / Hotspot)",protocol:"hysteria2",address:$ip,port:443,password:$hy2,obfs:"salamander",obfsPassword:$hy2obfs,sni:$sni,tls:true,insecure:true,priority:7}
        ]
      }')
  else
    BUNDLE=$(jq -nc \
      --arg name "Skynet AWS (${UNAME})" \
      --arg ip "$SERVER_IP" \
      --arg uuid "$UUUID" \
      --arg sni "$REALITY_SNI" \
      --arg pbk "$PUBLIC_KEY" \
      --arg sid "$SHORT_ID" \
      --arg hy2 "$UHY2" \
      --arg hy2obfs "$HY2_OBFS_PASS" \
      '{
        v: 1,
        name: $name,
        provider: "AWS Direct REALITY Stealth",
        adaptive: true,
        strategies: [
          {id:"aws-reality",label:"AWS Direct REALITY Vision • Zero ASN Mismatch",protocol:"vless",address:$ip,port:443,uuid:$uuid,flow:"xtls-rprx-vision",transport:"tcp",sni:$sni,tls:true,reality:true,publicKey:$pbk,shortId:$sid,fingerprint:"chrome",tlsFragment:false,priority:1},
          {id:"aws-reality-frag",label:"AWS Direct REALITY • Anti-DPI Fragment",protocol:"vless",address:$ip,port:443,uuid:$uuid,flow:"xtls-rprx-vision",transport:"tcp",sni:$sni,tls:true,reality:true,publicKey:$pbk,shortId:$sid,fingerprint:"firefox",tlsFragment:true,priority:2},
          {id:"aws-reality-rand",label:"AWS Direct REALITY • Randomized uTLS",protocol:"vless",address:$ip,port:443,uuid:$uuid,flow:"xtls-rprx-vision",transport:"tcp",sni:$sni,tls:true,reality:true,publicKey:$pbk,shortId:$sid,fingerprint:"randomized",tlsFragment:true,priority:3},
          {id:"aws-hy2",label:"Turbo QUIC • Hysteria2",protocol:"hysteria2",address:$ip,port:443,password:$hy2,obfs:"salamander",obfsPassword:$hy2obfs,sni:$sni,tls:true,insecure:true,priority:4}
        ]
      }')
  fi

  URI="skynet://$(printf '%s' "$BUNDLE" | base64 -w 0 | tr '+/' '-_' | tr -d '=')"
  printf '%s' "$URI" > "/var/www/skynet-passes/${UNAME}.txt"
  chmod 644 "/var/www/skynet-passes/${UNAME}.txt"
done
REBUILD_EOF
chmod 755 /usr/local/bin/skynet-rebuild-passes

# Tool 1: Link or Swap CloudFront Distribution Domain
cat >/usr/local/bin/skynet-link-cloudfront <<'LINK_EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ $EUID -ne 0 ]] && { echo "Run: sudo skynet-link-cloudfront <dxxxxxx.cloudfront.net>"; exit 1; }
NEW_CF=$(echo "${1:-}" | sed -E 's|^https?://||; s|/.*$||')
[[ -z "$NEW_CF" ]] && { echo "Usage: sudo skynet-link-cloudfront <dxxxxxx.cloudfront.net>"; exit 1; }

sed -i "s|^CF_DOMAIN=.*|CF_DOMAIN=\"${NEW_CF}\"|" /etc/skynet-shield/aws-meta.env
/usr/local/bin/skynet-rebuild-passes
source /etc/skynet-shield/aws-meta.env

echo ""
echo "=== CloudFront Invisible Cloak Linked (${NEW_CF})! ==="
echo "Your EC2 IP (${SERVER_IP}) is now 100% hidden behind Amazon CloudFront."
echo ""
echo "Admin Auto-Updating Pass URL (copy into Skynet Shield):"
echo "  https://${NEW_CF}/pass/${PASS_SECRET}/admin.txt"
echo ""
echo "Mint passes for non-technical friends anytime:"
echo "  sudo skynet-add-friend alice"
echo ""
LINK_EOF
chmod 755 /usr/local/bin/skynet-link-cloudfront

# Tool 2: Mint Isolated Friend Access Pass
cat >/usr/local/bin/skynet-add-friend <<'ADD_EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ $EUID -ne 0 ]] && { echo "Run: sudo skynet-add-friend <friend_name>"; exit 1; }
RAW_NAME="${1:-}"
[[ -z "$RAW_NAME" ]] && { echo "Usage: sudo skynet-add-friend <friend_name>"; exit 1; }
CLEAN_NAME=$(echo "$RAW_NAME" | tr -cd 'a-zA-Z0-9_-' | tr '[:upper:]' '[:lower:]')

if jq -e --arg n "$CLEAN_NAME" '.[] | select(.name == $n)' /etc/skynet-shield/users.json >/dev/null; then
  echo "Friend '${CLEAN_NAME}' already exists — printing their pass below:"
else
  NEW_UUID=$(/usr/local/bin/sing-box generate uuid)
  NEW_HY2=$(openssl rand -hex 16)

  TMP_U=$(mktemp)
  jq --arg n "$CLEAN_NAME" --arg u "$NEW_UUID" --arg h "$NEW_HY2" \
    '. += [{"name": $n, "uuid": $u, "hy2Password": $h}]' /etc/skynet-shield/users.json > "$TMP_U"
  mv "$TMP_U" /etc/skynet-shield/users.json
  chmod 600 /etc/skynet-shield/users.json

  TMP_CFG=$(mktemp)
  jq --arg n "$CLEAN_NAME" --arg u "$NEW_UUID" --arg h "$NEW_HY2" \
    '(.inbounds[] | select(.tag=="vless-ws-cloudfront") | .users) += [{"name": $n, "uuid": $u}]
     | (.inbounds[] | select(.tag=="vless-reality-443") | .users) += [{"name": $n, "uuid": $u, "flow": "xtls-rprx-vision"}]
     | (.inbounds[] | select(.tag=="hysteria2-udp-443") | .users) += [{"name": $n, "password": $h}]' \
    /etc/skynet-shield/config.json > "$TMP_CFG"

  /usr/local/bin/sing-box check -c "$TMP_CFG"
  mv "$TMP_CFG" /etc/skynet-shield/config.json
  chmod 600 /etc/skynet-shield/config.json
  systemctl restart skynet-shield.service
  /usr/local/bin/skynet-rebuild-passes
fi

source /etc/skynet-shield/aws-meta.env
echo ""
echo "=================================================================="
echo "  1-CLICK ACCESS PASS FOR: ${CLEAN_NAME}"
echo "=================================================================="
if [[ -n "${CF_DOMAIN}" ]]; then
  echo "Send this Auto-Updating Link (Recommended — heals automatically!):"
  echo "  https://${CF_DOMAIN}/pass/${PASS_SECRET}/${CLEAN_NAME}.txt"
  echo ""
fi
echo "Offline Backup Bundle:"
cat "/var/www/skynet-passes/${CLEAN_NAME}.txt"
echo ""
echo ""
ADD_EOF
chmod 755 /usr/local/bin/skynet-add-friend

# Tool 3: Emergency Disguise & IP Rotation (if campus IT ever flags an IP or path!)
cat >/usr/local/bin/skynet-rotate-disguise <<'ROT_EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ $EUID -ne 0 ]] && { echo "Run: sudo skynet-rotate-disguise [optional_new_cloudfront_domain]"; exit 1; }
source /etc/skynet-shield/aws-meta.env

# Re-detect public IP in case you attached a brand-new AWS Elastic IP!
LATEST_IP=$(curl -4 -fsSL https://checkip.amazonaws.com | tr -d '[:space:]' || echo "$SERVER_IP")
NEW_CF="${1:-$CF_DOMAIN}"
NEW_CF=$(echo "$NEW_CF" | sed -E 's|^https?://||; s|/.*$||')
NEW_WS="/assets/v3/telemetry-$(openssl rand -hex 8)"
NEW_SID=$(openssl rand -hex 8)

# Cycle between genuine AWS SNIs so ASN=AS16509 always matches!
case "$REALITY_SNI" in
  docs.aws.amazon.com) NEXT_SNI="d1.awsstatic.com" ;;
  d1.awsstatic.com)    NEXT_SNI="aws.amazon.com" ;;
  *)                   NEXT_SNI="docs.aws.amazon.com" ;;
esac

# Update Nginx WS location
sed -i "s|location ${WS_PATH}|location ${NEW_WS}|" /etc/nginx/sites-available/skynet-origin.conf
nginx -t && systemctl reload nginx

# Update sing-box config
TMP_CFG=$(mktemp)
jq --arg ws "$NEW_WS" --arg sni "$NEXT_SNI" --arg sid "$NEW_SID" \
  '(.inbounds[] | select(.tag=="vless-ws-cloudfront") | .transport.path) = $ws
   | (.inbounds[] | select(.tag=="vless-reality-443") | .tls.server_name) = $sni
   | (.inbounds[] | select(.tag=="vless-reality-443") | .tls.reality.handshake.server) = $sni
   | (.inbounds[] | select(.tag=="vless-reality-443") | .tls.reality.short_id) = [$sid]' \
  /etc/skynet-shield/config.json > "$TMP_CFG"
/usr/local/bin/sing-box check -c "$TMP_CFG"
mv "$TMP_CFG" /etc/skynet-shield/config.json
chmod 600 /etc/skynet-shield/config.json
systemctl restart skynet-shield.service

sed -i "s|^SERVER_IP=.*|SERVER_IP=\"${LATEST_IP}\"|" /etc/skynet-shield/aws-meta.env
sed -i "s|^CF_DOMAIN=.*|CF_DOMAIN=\"${NEW_CF}\"|" /etc/skynet-shield/aws-meta.env
sed -i "s|^WS_PATH=.*|WS_PATH=\"${NEW_WS}\"|" /etc/skynet-shield/aws-meta.env
sed -i "s|^REALITY_SNI=.*|REALITY_SNI=\"${NEXT_SNI}\"|" /etc/skynet-shield/aws-meta.env
sed -i "s|^SHORT_ID=.*|SHORT_ID=\"${NEW_SID}\"|" /etc/skynet-shield/aws-meta.env

/usr/local/bin/skynet-rebuild-passes
echo ""
echo "=== Disguise Rotated Successfully! ==="
echo "  Public IP:    ${LATEST_IP}"
echo "  CloudFront:   ${NEW_CF:-Not linked yet}"
echo "  New WS Path:  ${NEW_WS}"
echo "  New AWS SNI:  ${NEXT_SNI}"
echo "All friends using Auto-Updating CloudFront Pass URLs will receive the new routes automatically!"
ROT_EOF
chmod 755 /usr/local/bin/skynet-rotate-disguise

# Build initial pass files
/usr/local/bin/skynet-rebuild-passes

echo ""
echo -e "${GREEN}==============================================================================${NC}"
echo -e "${GREEN}  SKYNET AWS GHOST SERVER DEPLOYED! (WARP-BLOCK-PROOF EDITION)${NC}"
echo -e "${GREEN}==============================================================================${NC}"
echo ""
echo -e "${CYAN}NEXT STEP (2 Minutes — Makes Your Server IP 100% Invisible via CloudFront):${NC}"
echo -e "  1. Open AWS Console -> CloudFront -> Create Distribution:"
echo -e "     • Origin domain:          ${YELLOW}${EC2_PUBLIC_DNS}${NC}"
echo -e "     • Protocol:               ${YELLOW}HTTP only${NC}  |  HTTP Port: ${YELLOW}8080${NC}"
echo -e "     • Viewer protocol policy: ${YELLOW}Redirect HTTP to HTTPS${NC}"
echo -e "     • Allowed HTTP methods:   ${YELLOW}GET, HEAD, OPTIONS, PUT, POST, PATCH, DELETE${NC}"
echo -e "     • Cache policy:           ${YELLOW}CachingDisabled${NC}"
echo -e "     • Origin request policy:  ${YELLOW}AllViewerExceptHostHeader${NC}"
echo -e "     • Web Application Firewall (WAF): ${YELLOW}Do not enable security protections${NC} (saves \$14/mo!)"
echo -e "  2. Copy your new CloudFront domain (e.g. d1234abcd.cloudfront.net) and run:"
echo -e "     ${GREEN}sudo skynet-link-cloudfront d1234abcd.cloudfront.net${NC}"
echo ""
echo -e "${CYAN}Want to test Direct AWS REALITY right now before CloudFront finishes deploying?${NC}"
cat /var/www/skynet-passes/admin.txt
echo ""
echo ""
