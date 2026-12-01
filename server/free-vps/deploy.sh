#!/usr/bin/env bash
# ==============================================================================
# Skynet Shield — Free VPS Adaptive Multi-Protocol Server Installer
# Compatible with: Oracle Cloud Always Free (ARM64/AMD64), AWS/GCP Free Tier,
#                  or any Ubuntu 20.04+/Debian 11+ server.
#
# Installs sing-box with 3 simultaneous anti-DPI protocols:
#   1. VLESS + REALITY (TCP 443, XTLS-Vision, SNI camouflage)
#   2. VLESS + WebSocket + TLS (TCP 8443, Cloudflare CDN-ready)
#   3. Hysteria 2 + Salamander Obfuscation (UDP 443, QUIC stealth)
#
# Outputs a single `skynet://` Adaptive Bundle URI that you paste directly into
# the Skynet Shield Windows, Linux, or Android app!
# ==============================================================================
set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'; YELLOW='\033[1;33m'; NC='\033[0m'
log()  { echo -e "${CYAN}[SKYNET]${NC} $*"; }
ok()   { echo -e "${GREEN}[  OK  ]${NC} $*"; }
warn() { echo -e "${YELLOW}[ WARN ]${NC} $*"; }
err()  { echo -e "${RED}[ FAIL ]${NC} $*" >&2; exit 1; }

[[ $EUID -ne 0 ]] && err "Please run as root: sudo bash deploy.sh"

# Configurable parameters (override via environment variables if desired)
REALITY_SNI="${REALITY_SNI:-www.microsoft.com}"
CDN_DOMAIN="${CDN_DOMAIN:-}"
SERVER_NAME="${SERVER_NAME:-Skynet-VPS}"
WS_PATH="${WS_PATH:-/api/v2/stream-$(openssl rand -hex 6)}"

log "Updating packages and installing dependencies..."
apt-get update -qq
apt-get install -y -qq curl jq openssl ca-certificates tar gzip >/dev/null

# Enable TCP BBR for fast, low-jitter performance on congested college Wi-Fi
log "Enabling TCP BBR congestion control..."
cat >/etc/sysctl.d/99-skynet-bbr.conf <<'EOF'
net.core.default_qdisc=fq
net.ipv4.tcp_congestion_control=bbr
net.core.rmem_max=16777216
net.core.wmem_max=16777216
EOF
sysctl --system >/dev/null 2>&1 || true

# Detect architecture and install latest sing-box
ARCH=$(uname -m)
case "$ARCH" in
  x86_64|amd64)  SB_ARCH="amd64" ;;
  aarch64|arm64) SB_ARCH="arm64" ;;
  *) err "Unsupported architecture: $ARCH" ;;
esac

log "Fetching latest sing-box (${SB_ARCH})..."
SB_VERSION=$(curl -fsSL https://api.github.com/repos/SagerNet/sing-box/releases/latest | jq -r '.tag_name' | sed 's/^v//')
SB_URL="https://github.com/SagerNet/sing-box/releases/download/v${SB_VERSION}/sing-box-${SB_VERSION}-linux-${SB_ARCH}.tar.gz"
TMP_DIR=$(mktemp -d)
curl -fsSL "$SB_URL" -o "$TMP_DIR/sing-box.tar.gz"
tar -xzf "$TMP_DIR/sing-box.tar.gz" -C "$TMP_DIR"
install -m 755 "$TMP_DIR/sing-box-${SB_VERSION}-linux-${SB_ARCH}/sing-box" /usr/local/bin/sing-box
rm -rf "$TMP_DIR"
ok "Installed sing-box v${SB_VERSION}"

# Generate cryptographic secrets
UUID=$(/usr/local/bin/sing-box generate uuid)
KEYPAIR=$(/usr/local/bin/sing-box generate reality-keypair)
PRIVATE_KEY=$(echo "$KEYPAIR" | awk '/PrivateKey/{print $2}')
PUBLIC_KEY=$(echo "$KEYPAIR" | awk '/PublicKey/{print $2}')
SHORT_ID=$(openssl rand -hex 8)
HY2_PASSWORD=$(openssl rand -hex 16)
HY2_OBFS_PASS=$(openssl rand -hex 12)

SERVER_IP=$(curl -4 -fsSL https://api.ipify.org || curl -4 -fsSL https://ifconfig.me)
ok "Detected public IPv4: ${SERVER_IP}"

# Generate self-signed TLS cert for Hysteria2 + fallback WS-TLS (or use real cert if CDN_DOMAIN set)
mkdir -p /etc/skynet-shield/certs
openssl req -x509 -nodes -newkey ec:<(openssl ecparam -name prime256v1) \
  -keyout /etc/skynet-shield/certs/server.key \
  -out /etc/skynet-shield/certs/server.crt \
  -subj "/CN=${CDN_DOMAIN:-$REALITY_SNI}" -days 3650 2>/dev/null
chmod 600 /etc/skynet-shield/certs/server.key

# Write multi-protocol sing-box server configuration
cat >/etc/skynet-shield/config.json <<EOF
{
  "log": {
    "level": "error",
    "timestamp": false
  },
  "inbounds": [
    {
      "type": "vless",
      "tag": "vless-reality-443",
      "listen": "::",
      "listen_port": 443,
      "users": [
        {
          "uuid": "${UUID}",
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
      "type": "vless",
      "tag": "vless-ws-8443",
      "listen": "::",
      "listen_port": 8443,
      "users": [
        {
          "uuid": "${UUID}"
        }
      ],
      "tls": {
        "enabled": true,
        "certificate_path": "/etc/skynet-shield/certs/server.crt",
        "key_path": "/etc/skynet-shield/certs/server.key"
      },
      "transport": {
        "type": "ws",
        "path": "${WS_PATH}"
      }
    },
    {
      "type": "hysteria2",
      "tag": "hysteria2-udp-443",
      "listen": "::",
      "listen_port": 443,
      "users": [
        {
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

# Validate config before launching
/usr/local/bin/sing-box check -c /etc/skynet-shield/config.json || err "sing-box config validation failed!"

# Create hardened, zero-log sandboxed systemd service
cat >/etc/systemd/system/skynet-shield.service <<'EOF'
[Unit]
Description=Skynet Shield Adaptive VPN Server (sing-box)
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

# Open firewall ports (UFW or Oracle iptables)
if command -v ufw >/dev/null 2>&1 && ufw status | grep -q "active"; then
  ufw allow 443/tcp >/dev/null
  ufw allow 443/udp >/dev/null
  ufw allow 8443/tcp >/dev/null
fi
if command -v iptables >/dev/null 2>&1; then
  iptables -C INPUT -p tcp --dport 443 -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport 443 -j ACCEPT
  iptables -C INPUT -p udp --dport 443 -j ACCEPT 2>/dev/null || iptables -I INPUT -p udp --dport 443 -j ACCEPT
  iptables -C INPUT -p tcp --dport 8443 -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport 8443 -j ACCEPT
fi

# Construct adaptive skynet:// bundle JSON (URL-safe base64)
WS_HOST="${CDN_DOMAIN:-$SERVER_IP}"
WS_INSECURE=$([[ -z "$CDN_DOMAIN" ]] && echo "true" || echo "false")

BUNDLE_JSON=$(jq -nc \
  --arg name "$SERVER_NAME" \
  --arg ip "$SERVER_IP" \
  --arg uuid "$UUID" \
  --arg sni "$REALITY_SNI" \
  --arg pbk "$PUBLIC_KEY" \
  --arg sid "$SHORT_ID" \
  --arg wspath "$WS_PATH" \
  --arg wshost "$WS_HOST" \
  --argjson wsinsecure "$WS_INSECURE" \
  --arg hy2pass "$HY2_PASSWORD" \
  --arg hy2obfs "$HY2_OBFS_PASS" \
  '{
    v: 1,
    name: $name,
    provider: "Self-Hosted Free VPS",
    adaptive: true,
    strategies: [
      {
        id: "vps-reality-443-chrome",
        label: "Stealth REALITY • TCP 443 (Chrome)",
        protocol: "vless",
        address: $ip,
        port: 443,
        uuid: $uuid,
        flow: "xtls-rprx-vision",
        transport: "tcp",
        sni: $sni,
        tls: true,
        reality: true,
        publicKey: $pbk,
        shortId: $sid,
        fingerprint: "chrome",
        tlsFragment: false,
        priority: 1
      },
      {
        id: "vps-reality-443-frag",
        label: "Stealth REALITY • TLS Fragment (Firefox)",
        protocol: "vless",
        address: $ip,
        port: 443,
        uuid: $uuid,
        flow: "xtls-rprx-vision",
        transport: "tcp",
        sni: $sni,
        tls: true,
        reality: true,
        publicKey: $pbk,
        shortId: $sid,
        fingerprint: "firefox",
        tlsFragment: true,
        priority: 2
      },
      {
        id: "vps-hysteria2-udp443",
        label: "Turbo QUIC • Hysteria2 Salamander (UDP 443)",
        protocol: "hysteria2",
        address: $ip,
        port: 443,
        password: $hy2pass,
        obfs: "salamander",
        obfsPassword: $hy2obfs,
        sni: $sni,
        tls: true,
        insecure: true,
        priority: 3
      },
      {
        id: "vps-ws-8443",
        label: "Fallback WS+TLS • Port 8443 (CDN Ready)",
        protocol: "vless",
        address: $wshost,
        port: 8443,
        uuid: $uuid,
        transport: "ws",
        path: $wspath,
        hostHeader: $wshost,
        sni: $wshost,
        tls: true,
        insecure: $wsinsecure,
        fingerprint: "safari",
        tlsFragment: true,
        priority: 4
      }
    ]
  }')

SKYNET_URI="skynet://$(printf '%s' "$BUNDLE_JSON" | base64 -w 0 | tr '+/' '-_' | tr -d '=')"
VLESS_REALITY_URI="vless://${UUID}@${SERVER_IP}:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=${REALITY_SNI}&fp=chrome&pbk=${PUBLIC_KEY}&sid=${SHORT_ID}&type=tcp#${SERVER_NAME}-REALITY"
HY2_URI="hysteria2://${HY2_PASSWORD}@${SERVER_IP}:443?obfs=salamander&obfs-password=${HY2_OBFS_PASS}&sni=${REALITY_SNI}&insecure=1#${SERVER_NAME}-Hysteria2"

cat >/etc/skynet-shield/client-bundle.txt <<EOF
SKYNET_ADAPTIVE_BUNDLE=${SKYNET_URI}
VLESS_REALITY=${VLESS_REALITY_URI}
HYSTERIA2=${HY2_URI}
EOF
chmod 600 /etc/skynet-shield/client-bundle.txt

echo ""
echo -e "${GREEN}========================================================================${NC}"
echo -e "${GREEN}  SKYNET SHIELD ADAPTIVE SERVER IS LIVE!${NC}"
echo -e "${GREEN}========================================================================${NC}"
echo ""
echo -e "${CYAN}1) Paste this Adaptive Bundle into Skynet Shield (Windows/Linux/Android):${NC}"
echo -e "${YELLOW}${SKYNET_URI}${NC}"
echo ""
echo -e "${CYAN}2) Individual VLESS-REALITY URI:${NC}"
echo "${VLESS_REALITY_URI}"
echo ""
echo -e "${CYAN}3) Individual Hysteria2 URI:${NC}"
echo "${HY2_URI}"
echo ""
echo -e "Saved credentials to: /etc/skynet-shield/client-bundle.txt"
echo -e "Remember: On Oracle Cloud / AWS / GCP, also open TCP 443, UDP 443, TCP 8443 in your Cloud Security List / Firewall!"
