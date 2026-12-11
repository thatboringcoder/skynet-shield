# Local development and reliability lab

No AWS account or public endpoint is required. Use a private LAN or host-only virtual network you own or have permission to test. Do not run probes against campus or third-party networks without authorization.

## Setup

1. Install Flutter and the project's pinned sing-box version from verified upstream releases. Run `flutter doctor`, `flutter pub get`, `flutter analyze`, and `flutter test` from `app/`.
2. Use a Linux VM with a host-only adapter as a private test server. Configure a standard authenticated VPN endpoint following the engine's official documentation; import its profile manually. Keep test credentials out of Git and release binaries.
3. Run a local HTTP test service on a separate private VM; confirm the client can access it through the authorized tunnel. Record baseline latency and throughput. Use a console connection to the VM so network experiments cannot lock you out.

## Reliability experiments

Apply impairments only to the dedicated test VM interface. Substitute its actual interface name for `eth1` after checking `ip link`.

```sh
sudo tc qdisc replace dev eth1 root netem delay 50ms
sudo tc qdisc replace dev eth1 root netem loss 1%
sudo tc qdisc replace dev eth1 root netem delay 100ms loss 2%
sudo tc qdisc del dev eth1 root
```

Run one condition at a time, repeat each condition at least five times, and restore the baseline afterwards. Test clean disconnect, server shutdown, app restart and network changes. Record connection success, median and p95 latency, recovery time, throughput, CPU and memory. Check for unexpected traffic outside the tunnel using test-only destinations. No real user data is required.

## Acceptance criteria

- Build and unit tests pass; engine binary digest is verified before execution.
- Connect and disconnect reliably on a private network; routes and DNS are restored after disconnect and failure.
- No private subscription credentials in artifacts, logs or repository.
- Publish measured results and limitations rather than claiming anonymity or universal leak protection.

## Next engineering steps

Separate controller responsibilities into lifecycle, profile storage and telemetry; introduce cancellation and single-flight state transitions; add deterministic unit and integration tests before changing transport selection. The lab is a documented plan, not a verified end-to-end deployment.
