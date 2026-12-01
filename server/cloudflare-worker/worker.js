/**
 * Skynet Shield — Zero-Cost Cloudflare Worker Edge Tunnel (VLESS over WebSocket)
 *
 * Runs on Cloudflare Workers Free Tier (100,000 requests/day, NO credit card needed).
 * Traffic travels over standard HTTPS/WSS port 443 through Cloudflare's global edge,
 * making it virtually indistinguishable from normal HTTPS browsing to campus firewalls.
 *
 * QUICK SETUP (3 minutes):
 * 1. Create a free account at https://dash.cloudflare.com
 * 2. Go to Workers & Pages -> Create -> Create Worker
 * 3. Paste this entire file and click "Deploy"
 * 4. Change USER_ID below (or set env var `UUID` in Worker Settings -> Variables)
 * 5. Visit https://<your-worker>.workers.dev/<YOUR_UUID> to copy your `skynet://` Adaptive Bundle!
 */

import { connect } from 'cloudflare:sockets';

// Replace with your own UUID v4 (or set the UUID environment variable in Cloudflare Dashboard)
let USER_ID = 'd342d11e-d424-4583-b36e-524ab1f0afa4';

// Optional fallback relay IP when connecting to other Cloudflare-hosted sites.
// You can override this with the PROXYIP environment variable.
let FALLBACK_PROXY_IP = 'cdn.xn--b6gac.eu.org';

const WS_READY_STATE_OPEN = 1;
const WS_READY_STATE_CLOSING = 2;

export default {
  async fetch(request, env, ctx) {
    try {
      const uuid = (env.UUID || USER_ID).trim().toLowerCase();
      const proxyIP = (env.PROXYIP || FALLBACK_PROXY_IP).trim();
      const upgradeHeader = request.headers.get('Upgrade');
      const url = new URL(request.url);

      // Handle WebSocket VLESS tunnel upgrade
      if (upgradeHeader && upgradeHeader.toLowerCase() === 'websocket') {
        const customProxy = url.searchParams.get('proxyip');
        return await handleVlessWebSocket(request, uuid, customProxy || proxyIP);
      }

      // Secret config generator endpoint: https://<host>/<uuid>
      if (url.pathname === `/${uuid}`) {
        return buildAdaptiveConfigPage(url.host, uuid);
      }

      // Raw adaptive bundle JSON/URI endpoint: https://<host>/<uuid>/bundle
      if (url.pathname === `/${uuid}/bundle`) {
        const bundleUri = generateSkynetBundleUri(url.host, uuid);
        return new Response(bundleUri, {
          status: 200,
          headers: { 'Content-Type': 'text/plain; charset=utf-8' },
        });
      }

      // Active-probe camouflage: return an innocuous landing page for any other path
      return new Response(
        `<!doctype html><html><head><meta charset="utf-8"><title>Edge Status</title></head>` +
        `<body style="font-family:system-ui;background:#0a0e17;color:#94a3b8;display:grid;place-items:center;height:100vh;margin:0">` +
        `<div><h2 style="color:#e2e8f0;margin:0 0 8px">200 OK — Edge Node Healthy</h2>` +
        `<p style="margin:0;font-size:14px">Region: ${request.cf?.colo || 'GLOBAL'} • Protocol: HTTPS/TLS 1.3</p></div></body></html>`,
        {
          status: 200,
          headers: { 'Content-Type': 'text/html; charset=utf-8' },
        }
      );
    } catch (err) {
      return new Response(`Edge error: ${err?.message || err}`, { status: 500 });
    }
  },
};

function generateSkynetBundleUri(host, uuid) {
  const bundle = {
    v: 1,
    name: `Skynet Edge (${host.split('.')[0]})`,
    provider: 'Cloudflare Workers Free',
    adaptive: true,
    strategies: [
      {
        id: 'cf-ws-443-chrome',
        label: 'Primary Edge • WS+TLS 443 (Chrome)',
        protocol: 'vless',
        address: host,
        port: 443,
        uuid,
        transport: 'ws',
        path: '/?ed=2048',
        hostHeader: host,
        sni: host,
        tls: true,
        fingerprint: 'chrome',
        tlsFragment: false,
        priority: 1,
      },
      {
        id: 'cf-ws-8443-firefox',
        label: 'Alt Port • WS+TLS 8443 (Firefox)',
        protocol: 'vless',
        address: host,
        port: 8443,
        uuid,
        transport: 'ws',
        path: '/?ed=2048',
        hostHeader: host,
        sni: host,
        tls: true,
        fingerprint: 'firefox',
        tlsFragment: false,
        priority: 2,
      },
      {
        id: 'cf-ws-cleanip-frag',
        label: 'Anti-DPI Clean IP • TLS Fragment (Safari)',
        protocol: 'vless',
        address: '104.16.132.229',
        port: 443,
        uuid,
        transport: 'ws',
        path: '/?ed=2048',
        hostHeader: host,
        sni: host,
        tls: true,
        fingerprint: 'safari',
        tlsFragment: true,
        priority: 3,
      },
      {
        id: 'cf-ws-2053-random',
        label: 'Stealth Port 2053 • Randomized uTLS',
        protocol: 'vless',
        address: host,
        port: 2053,
        uuid,
        transport: 'ws',
        path: '/?ed=2048',
        hostHeader: host,
        sni: host,
        tls: true,
        fingerprint: 'randomized',
        tlsFragment: true,
        priority: 4,
      },
      {
        id: 'cf-ws-2083-cleanip2',
        label: 'Backup Edge IP • Port 2083 + Fragment',
        protocol: 'vless',
        address: '104.17.148.22',
        port: 2083,
        uuid,
        transport: 'ws',
        path: '/?ed=2048',
        hostHeader: host,
        sni: host,
        tls: true,
        fingerprint: 'chrome',
        tlsFragment: true,
        priority: 5,
      },
    ],
  };

  const json = JSON.stringify(bundle);
  const encoded = btoa(unescape(encodeURIComponent(json)))
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');
  return `skynet://${encoded}`;
}

function buildAdaptiveConfigPage(host, uuid) {
  const skynetUri = generateSkynetBundleUri(host, uuid);
  const vlessUri =
    `vless://${uuid}@${host}:443?encryption=none&security=tls&sni=${encodeURIComponent(host)}` +
    `&fp=chrome&type=ws&host=${encodeURIComponent(host)}&path=${encodeURIComponent('/?ed=2048')}#Skynet-CF-Edge`;

  const html = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>Skynet Shield — Adaptive Edge Config</title>
<style>
  body{font-family:system-ui,-apple-system,sans-serif;background:#080c14;color:#e2e8f0;max-width:760px;margin:40px auto;padding:0 20px;line-height:1.5}
  .card{background:#111827;border:1px solid #1f2937;border-radius:14px;padding:20px;margin-bottom:18px}
  h1{color:#00f0ff;margin:0 0 8px;font-size:24px}
  code,textarea{font-family:ui-monospace,SFMono-Regular,Menlo,monospace;background:#05080f;color:#34d399;border:1px solid #1e293b;border-radius:8px;padding:12px;width:100%;box-sizing:border-box;font-size:12px}
  button{background:#00f0ff;color:#041018;border:none;border-radius:8px;padding:10px 16px;font-weight:700;cursor:pointer;margin-top:10px}
  .pill{display:inline-block;padding:3px 10px;border-radius:999px;background:#064e3b;color:#6ee7b7;font-size:12px;font-weight:600}
</style>
</head>
<body>
  <div class="card">
    <span class="pill">ACTIVE • 5 ADAPTIVE STRATEGIES</span>
    <h1>Skynet Shield Edge Bundle</h1>
    <p>Copy the <code>skynet://</code> adaptive bundle below and paste it into <b>Skynet Shield</b> (Windows, Linux, or Android). If your campus firewall blocks port 443 or a specific TLS fingerprint, Skynet automatically switches ports, Clean Edge IPs, and TLS fragmentation.</p>
    <textarea id="skynet" rows="4" readonly>${skynetUri}</textarea>
    <button onclick="navigator.clipboard.writeText(document.getElementById('skynet').value);this.textContent='Copied Skynet Bundle!'">Copy skynet:// Adaptive Bundle</button>
  </div>
  <div class="card">
    <h3>Standard VLESS URI (Fallback)</h3>
    <textarea id="vless" rows="3" readonly>${vlessUri}</textarea>
    <button onclick="navigator.clipboard.writeText(document.getElementById('vless').value);this.textContent='Copied VLESS URI!'">Copy vless:// URI</button>
  </div>
</body>
</html>`;

  return new Response(html, {
    status: 200,
    headers: { 'Content-Type': 'text/html; charset=utf-8' },
  });
}

async function handleVlessWebSocket(request, expectedUuid, proxyIP) {
  const webSocketPair = new WebSocketPair();
  const [client, webSocket] = Object.values(webSocketPair);
  webSocket.accept();

  let remoteSocketWrapper = { value: null };
  let isDns = false;
  const earlyDataHeader = request.headers.get('sec-websocket-protocol') || '';
  const readableWebSocketStream = makeReadableWebSocketStream(webSocket, earlyDataHeader);

  readableWebSocketStream
    .pipeTo(
      new WritableStream({
        async write(chunk) {
          if (isDns) return;
          if (remoteSocketWrapper.value) {
            const writer = remoteSocketWrapper.value.writable.getWriter();
            await writer.write(chunk);
            writer.releaseLock();
            return;
          }

          const parsed = parseVlessHeader(chunk, expectedUuid);
          if (parsed.hasError) {
            throw new Error(parsed.message);
          }

          const responseHeader = new Uint8Array([parsed.vlessVersion[0], 0]);
          const rawClientData = chunk.slice(parsed.rawDataIndex);

          if (parsed.isUDP) {
            if (parsed.portRemote === 53) {
              isDns = true;
              await handleDnsOverHttps(rawClientData, webSocket, responseHeader);
              return;
            }
            throw new Error('Only UDP port 53 (DNS) is supported on Cloudflare Workers');
          }

          await handleTcpOutbound(
            remoteSocketWrapper,
            parsed.addressRemote,
            parsed.portRemote,
            rawClientData,
            webSocket,
            responseHeader,
            proxyIP
          );
        },
        close() {},
        abort() {},
      })
    )
    .catch(() => {
      safeCloseWebSocket(webSocket);
    });

  return new Response(null, { status: 101, webSocket: client });
}

async function handleTcpOutbound(
  remoteSocketWrapper,
  addressRemote,
  portRemote,
  rawClientData,
  webSocket,
  vlessResponseHeader,
  proxyIP
) {
  async function connectAndWrite(address, port) {
    const tcpSocket = connect({ hostname: address, port });
    remoteSocketWrapper.value = tcpSocket;
    const writer = tcpSocket.writable.getWriter();
    await writer.write(rawClientData);
    writer.releaseLock();
    return tcpSocket;
  }

  async function retryWithProxy() {
    const [host, p] = proxyIP.split(':');
    const tcpSocket = await connectAndWrite(host, p ? Number(p) : portRemote);
    tcpSocket.closed.catch(() => {}).finally(() => safeCloseWebSocket(webSocket));
    await remoteSocketToWS(tcpSocket, webSocket, vlessResponseHeader, null);
  }

  const tcpSocket = await connectAndWrite(addressRemote, portRemote);
  await remoteSocketToWS(tcpSocket, webSocket, vlessResponseHeader, retryWithProxy);
}

async function remoteSocketToWS(remoteSocket, webSocket, vlessResponseHeader, retry) {
  let header = vlessResponseHeader;
  let hasIncomingData = false;

  await remoteSocket.readable
    .pipeTo(
      new WritableStream({
        async write(chunk) {
          hasIncomingData = true;
          if (webSocket.readyState !== WS_READY_STATE_OPEN) {
            throw new Error('WebSocket closed');
          }
          if (header) {
            webSocket.send(await new Blob([header, chunk]).arrayBuffer());
            header = null;
          } else {
            webSocket.send(chunk);
          }
        },
        close() {},
        abort() {},
      })
    )
    .catch(() => {
      safeCloseWebSocket(webSocket);
    });

  if (!hasIncomingData && retry) {
    await retry();
  }
}

async function handleDnsOverHttps(udpChunk, webSocket, vlessResponseHeader) {
  // Parse length-prefixed DNS query inside VLESS UDP frame and resolve via 1.1.1.1 DoH
  if (udpChunk.byteLength < 2) return;
  const view = new DataView(udpChunk.buffer, udpChunk.byteOffset, udpChunk.byteLength);
  const dnsLen = view.getUint16(0);
  const dnsQuery = udpChunk.slice(2, 2 + dnsLen);

  const resp = await fetch('https://1.1.1.1/dns-query', {
    method: 'POST',
    headers: { 'content-type': 'application/dns-message' },
    body: dnsQuery,
  });
  const dnsResult = new Uint8Array(await resp.arrayBuffer());
  const lenBuf = new Uint8Array([(dnsResult.byteLength >> 8) & 0xff, dnsResult.byteLength & 0xff]);
  if (webSocket.readyState === WS_READY_STATE_OPEN) {
    webSocket.send(await new Blob([vlessResponseHeader, lenBuf, dnsResult]).arrayBuffer());
  }
}

function makeReadableWebSocketStream(webSocketServer, earlyDataHeader) {
  let cancelled = false;
  return new ReadableStream({
    start(controller) {
      webSocketServer.addEventListener('message', (event) => {
        if (!cancelled) controller.enqueue(event.data);
      });
      webSocketServer.addEventListener('close', () => {
        safeCloseWebSocket(webSocketServer);
        if (!cancelled) controller.close();
      });
      webSocketServer.addEventListener('error', (err) => controller.error(err));

      const earlyData = base64ToArrayBuffer(earlyDataHeader);
      if (earlyData) controller.enqueue(earlyData);
    },
    cancel() {
      cancelled = true;
      safeCloseWebSocket(webSocketServer);
    },
  });
}

function parseVlessHeader(vlessBuffer, expectedUuid) {
  if (vlessBuffer.byteLength < 24) {
    return { hasError: true, message: 'Invalid VLESS payload length' };
  }
  const version = new Uint8Array(vlessBuffer.slice(0, 1));
  const incomingUuid = stringifyUuid(new Uint8Array(vlessBuffer.slice(1, 17)));
  if (incomingUuid !== expectedUuid) {
    return { hasError: true, message: 'Unauthorized UUID' };
  }

  const optLength = new Uint8Array(vlessBuffer.slice(17, 18))[0];
  const command = new Uint8Array(vlessBuffer.slice(18 + optLength, 19 + optLength))[0];
  const isUDP = command === 2;
  if (command !== 1 && command !== 2) {
    return { hasError: true, message: `Unsupported VLESS command: ${command}` };
  }

  const portIndex = 19 + optLength;
  const portRemote = new DataView(vlessBuffer.slice(portIndex, portIndex + 2)).getUint16(0);

  let addressIndex = portIndex + 2;
  const addressType = new Uint8Array(vlessBuffer.slice(addressIndex, addressIndex + 1))[0];
  let addressLength = 0;
  let addressValueIndex = addressIndex + 1;
  let addressValue = '';

  switch (addressType) {
    case 1: // IPv4
      addressLength = 4;
      addressValue = new Uint8Array(vlessBuffer.slice(addressValueIndex, addressValueIndex + 4)).join('.');
      break;
    case 2: // Domain
      addressLength = new Uint8Array(vlessBuffer.slice(addressValueIndex, addressValueIndex + 1))[0];
      addressValueIndex += 1;
      addressValue = new TextDecoder().decode(
        vlessBuffer.slice(addressValueIndex, addressValueIndex + addressLength)
      );
      break;
    case 3: { // IPv6
      addressLength = 16;
      const dv = new DataView(vlessBuffer.slice(addressValueIndex, addressValueIndex + 16));
      const ipv6 = [];
      for (let i = 0; i < 8; i++) ipv6.push(dv.getUint16(i * 2).toString(16));
      addressValue = ipv6.join(':');
      break;
    }
    default:
      return { hasError: true, message: `Unknown address type: ${addressType}` };
  }

  return {
    hasError: false,
    addressRemote: addressValue,
    portRemote,
    rawDataIndex: addressValueIndex + addressLength,
    vlessVersion: version,
    isUDP,
  };
}

function base64ToArrayBuffer(b64) {
  if (!b64) return null;
  try {
    const normalized = b64.replace(/-/g, '+').replace(/_/g, '/');
    const binary = atob(normalized);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
    return bytes.buffer;
  } catch {
    return null;
  }
}

function safeCloseWebSocket(socket) {
  try {
    if (socket.readyState === WS_READY_STATE_OPEN || socket.readyState === WS_READY_STATE_CLOSING) {
      socket.close();
    }
  } catch {}
}

const HEX = Array.from({ length: 256 }, (_, i) => (i + 0x100).toString(16).slice(1));
function stringifyUuid(arr) {
  return (
    HEX[arr[0]] + HEX[arr[1]] + HEX[arr[2]] + HEX[arr[3]] + '-' +
    HEX[arr[4]] + HEX[arr[5]] + '-' +
    HEX[arr[6]] + HEX[arr[7]] + '-' +
    HEX[arr[8]] + HEX[arr[9]] + '-' +
    HEX[arr[10]] + HEX[arr[11]] + HEX[arr[12]] + HEX[arr[13]] + HEX[arr[14]] + HEX[arr[15]]
  ).toLowerCase();
}
