---
name: DPI bypass troubleshooting
description: >-
  Use when diagnosing DPI blocking or failures of YouTube, Discord, Google, or
  similar services; testing or choosing a DPI-bypass profile or strategy;
  investigating TLS handshake stalls or media playback failures; checking
  whether routing, TUN or PBR setups interfere with a bypass; or isolating
  bypass tests from the agent's own API or SSH session.
---

# DPI bypass troubleshooting

## Machine stack

On this machine, DNS is handled by `dnscrypt-proxy`, TUN routing by `sing-box`,
and DPI bypass by `zapret.service`. The configuration and the user hostlists in
`~/zapret/hostlists` are maintained separately; see `docs/software.org` in the
chezmoi repository and the `chezmoi` skill before editing them.

## Diagnose by layer first

- Separate DNS failure, IP blackhole, TCP timeout, TLS/SNI filtering and
  application-level CDN failure before changing a profile.
- Compare TCP connect success with TLS handshake completion, HTTP with HTTPS,
  IPv4 with IPv6, and several hostnames or addresses of the same service.
  Repeat requests instead of trusting one attempt.
- For media services, parse a real playback URL and request a small byte range
  from the actual media host. A working landing page, redirect, ping, upload
  freeze test or generic reachability check does not prove playback works.
- Do not treat a summary score or a "best profile" label as proof. A profile
  can pass every generic check and still fail on a specific CDN path.

Example checks:

```sh
yt-dlp -J --no-playlist <url>
curl -sS -m 8 --connect-timeout 3 -r 0-65535 -o /dev/null \
  -w '%{http_code} %{time_appconnect} %{time_total}\n' <media-url>
```

Record the failing hostname, address, protocol and exact failure stage (DNS,
TCP connect, TLS handshake, read, or application response).

## Protect the agent's own connection

A model API or SSH session may depend on the same bypass being tested.

- Do not stop, restart or reconfigure the active bypass service while the
  current conversation relies on it.
- Prefer read-only checks first.
- For strategy experiments, isolate only test traffic with temporary rules,
  a separate queue or a separate routing path matching the target addresses
  only. Leave the active service and its configuration untouched.
- If isolation is not possible, ask the user to run the test in a terminal
  outside the agent session.
- Back up temporary state, verify the main service remains active, and remove
  all temporary rules and processes afterwards.

## Routing, TUN and PBR interactions

- A TUN or policy-routing setup can make traffic bypass or double-pass the
  bypass engine. Verify which interface packets really use and ensure bypass
  filters apply only to the physical WAN path, not to TUN traffic.
- Check that generated packets leave through the correct interface when PBR
  is enabled.
- Be aware of pre-NAT versus post-NAT interception modes. Packet marking in
  post-NAT mode can change behaviour of some desync actions; test the mode if
  a profile that works in isolation fails on the live path.
- Check the actual address family used by the client. An IPv4-only bypass
  sees nothing when the browser connects over IPv6, and vice versa.

## Update and rollback discipline

- Treat the bypass engine and local configuration/profiles as separate update
  units; updating one does not update the other.
- Back up outside the updatable tree before changing either.
- Know which paths an updater preserves and which it overwrites or deletes.
  Custom profiles and shared base files may be replaced; re-apply local
  invariants and validate configuration before restarting the service.
- Keep machine-specific topology, project names and fork names out of public
  repositories; keep such notes local.

## When bypass tuning is not the answer

If TCP connects but TLS to every node of a CDN times out, or a specific
address is blackholed, another strategy will not fix it. Switch to a different
node, DNS answer, route or tunnel, or wait for the network condition to
change. Do not keep enumerating profiles without checking that the failure is
still at the DPI layer.

## Verification checklist

- Real media range request returns the expected status and bytes repeatedly
  on more than one node when available.
- Regular sites and unrelated services still work.
- The main bypass service is active and unchanged after tests.
- No temporary queues, nftables tables or extra processes remain.
- The rollback path and backups are known before reporting completion.
