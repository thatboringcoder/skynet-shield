# Skynet Shield — Zero-Cost Cloudflare Worker Edge Tunnel

Deploy your own private, untraceable VPN edge tunnel in **3 minutes** with **zero server cost** and **no credit card required** (100,000 free requests/day on Cloudflare Workers).

## Quick Deploy via Cloudflare Dashboard (No CLI Needed)

1. Sign up free at [dash.cloudflare.com](https://dash.cloudflare.com).
2. Click **Workers & Pages** → **Create** → **Create Worker** → **Deploy**.
3. Click **Edit Code**, paste all of [`worker.js`](worker.js), and click **Save and Deploy**.
4. Open **Worker Settings → Variables and Secrets** and add:
   - `UUID`: Your own freshly generated UUID v4 (copy it from **Skynet Shield → Free Setup**).
   - `PROXYIP` *(optional)*: Fallback relay IP for Cloudflare-hosted sites.
5. Visit `https://<your-worker>.workers.dev/<YOUR_UUID>` to copy your 5-strategy **`skynet://`** Adaptive Bundle!

## Optional CLI Deploy (Wrangler)

```bash
npm install -g wrangler
wrangler login
# Edit UUID in wrangler.toml first!
wrangler deploy
```
