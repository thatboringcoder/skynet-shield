# Skynet managed service — implementation plan

This is the control-plane design for a consumer product, not a deployed service. No AWS dependency. Public launch remains blocked until a hosting account, gateway integration, security validation, provider permission and applicable legal review are complete.

## User experience

Install → activate (one-time private beta invitation) → connect → disconnect. Ordinary users never configure a server or paste a subscription URL. Advanced profiles remain available during development.

## API contract (proposed, not implemented)

- GET /v1/status: public service availability, API version, maintenance state; never expose infrastructure secrets.
- POST /v1/enroll: redeem a single-use invitation for a device session, with strict rate limiting and expiration.
- POST /v1/session: authenticate the device, authorize access and return its individual short-lived gateway configuration over HTTPS. Do not return an administrator credential or a shared subscription.
- DELETE /v1/device: revoke device access and remove the corresponding gateway authorization.
- Server-side gateway health and capacity drive admission; do not accept a client-supplied arbitrary destination or expose internal admin APIs.

Store credentials in platform secure storage, not SharedPreferences. Use audited authentication and gateway key-management components rather than inventing cryptography. Keep management traffic separate from user tunnel traffic. No sensitive payloads in logs. Verify tunnel establishment before the UI reports connected.

## Hosting

Start with one small Linux VM on a provider that explicitly permits the intended VPN use. Evaluate Oracle Always Free or student credits before paying; verification, regional capacity and egress limits still apply. A paid VM requires owner approval. An API-only serverless platform is not a substitute for a full VPN gateway. No public endpoint should be deployed from this branch until the beta gates below pass.

## Beta gates

- [ ] Review provider terms and applicable public VPN obligations.
- [ ] Implement authenticated provisioning and gateway-side revocation; verify per-device isolation.
- [ ] Test local gateway and device enrollment in an authorized private environment.
- [ ] Test connectivity, DNS/routing cleanup, reconnects and platform permission handling.
- [ ] Add rate limits, quotas, capacity alerts, abuse response and a privacy policy.
- [ ] Verify Windows, Linux and Android build and runtime behavior.
- [ ] Release a signed, limited invitation-only beta; do not claim anonymity or universal leak protection.

The current branch changes the client presentation and release pipeline. Automatic enrollment and a live managed gateway are not yet present.
