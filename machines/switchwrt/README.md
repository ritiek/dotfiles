# switchwrt

OpenWrt image for a Radxa Cubie A5E (aarch64, 1 GB) that sits behind the house
ONT and acts as the real router. Built declaratively from upstream OpenWrt with
[ayles/nix-openwrt](https://github.com/ayles/nix-openwrt); see
[`image.nix`](./image.nix) for the full build (fork pin, vendored LuCI apps,
USB3/SPI-NOR kernel patches, the ImageBuilder split that makes `files/` edits
cheap).

It is **not** a `nixosConfiguration` — there is no `deploy-rs` node for it. The
only flake output is `packages.aarch64-linux.switchwrt-sd` (an SD-card image).
"Deploying" means either reflashing that image or applying the same UCI over
SSH.

- SSH: key-only OpenSSH, keys baked from [`files/root/.ssh/authorized_keys`](./files/root/.ssh/authorized_keys).
  Over SSH, apply config changes with `/etc/init.d/sshd reload`, never `restart`: procd kills
  your session, and with it the restart, before sshd is started again.
- Secrets (VPN keys, Wi-Fi PSK, root hash, PPPoE creds) are **not** in the
  image — the `/nix/store` is world-readable. They are pushed at runtime by
  [`deploy-secrets.sh`](./deploy-secrets.sh); see "Secrets" below.

## Building and flashing

aarch64-only (the OpenWrt buildroot compiles natively). Build on an aarch64
host such as alcove:

```bash
# on an aarch64 machine with this repo checked out
nix build /etc/nixos#packages.aarch64-linux.switchwrt-sd
# -> ./result/...-sd.img.gz ; write it to the SD card
```

A `--dry-run` from x86_64 works for evaluation; the real build must be native.
After a reflash, push secrets (below) and restore the SSH host key, which is otherwise new:

```bash
sops decrypt --extract '["switchwrt_ssh_host_mldsa44_ed25519_key"]' machines/secrets.yaml \
  | ssh root@192.168.3.1 'cat > /etc/ssh/ssh_host_mldsa44_ed25519_key && /etc/init.d/sshd reload'
```

Everything else — network, firewall,
Wi-Fi AP, VPNs, mwan3 — is applied by the `files/etc/uci-defaults/*` one-shots
on first boot.

## Uplink modes

The image has one build-time knob, set in [`flake.nix`](/flake.nix) where
`switchwrt-sd` is imported:

```nix
switchwrt-sd = import ./machines/switchwrt/image.nix {
  inherit inputs pkgs;
  uplinkMode = "dhcp";   # or "pppoe"
};
```

| Mode | switchwrt starts | switchwrt WAN (`eth0`) | ONT role |
|------|------------------|------------------------|----------|
| **`dhcp`** (default) | State A (DHCP client), then upgrades to B opportunistically | DHCP → PPPoE | persistent A (routes, both radios on); helper bridges at runtime |
| **`pppoe`** | State B UCI pre-applied at first boot | PPPoE with the cloned ISP MAC | same persistent A; helper bridges at runtime |

Both profiles are now **one cable** and use the same A→B helper. `dhcp` is the
default: it starts with the ONT routing (safe, both radios on), then upgrades
to switchwrt-dials-PPPoE when the ONT's runtime root shell is available.
`pppoe` pre-applies the State B UCI at first boot (switchwrt dials immediately),
but the ONT is still left in its persistent State A; the helper performs the
runtime bridge, the 5 GHz re-MAC and the PPPoE-only ebtables filter, and rolls
back to A if it cannot. No ONT flash writes in either profile.

The `pppoe` first-boot script is
[`files-pppoe/99-uplink-pppoe`](./files-pppoe/99-uplink-pppoe); its header is
the authoritative description. Flipping modes is a one-word edit in
`flake.nix` plus a rebuild/flash.

**Deployed on 2026-12-06:** one cable, dynamic B from the `dhcp` image. The ONT
stays in its persistent State A (PPPoE, DHCP, both radios); the helper upgraded
it at boot: `nas1_0` `…:AB` enslaved, PPPoE-only ebtables, 5 GHz `…:AC`, ONT
dhcpd off; `network.house` `.250/24` on `eth0`, `br-lan` on `eth1` (local
`192.168.3.0/24` wired LAN), PPPoE `172.16.72.113`. Both ONT Wi-Fi bands and a
full ONT reboot were verified; the reboot re-upgrades automatically.
`97-wifi-ap` selects 5 GHz (ch36/HT40), and
[`92-uplink-lan-port`](./files/etc/uci-defaults/92-uplink-lan-port) leaves
`eth1` out of `br-lan` during State A; the helper re-adds it in B.

In this mode the uplink is DHCP, so `randomize-wwan-mac` gives `eth0` a fresh
locally-administered MAC on every boot and the ONT issues a new lease — do not
expect a fixed `192.168.2.x`. Find the box in the ONT's
LAN Settings → Client List (name `switchwrt`), or on its own AP at
`192.168.3.1`.

### What `pppoe` mode configures on switchwrt

(from `files-pppoe/99-uplink-pppoe`, applied once on first boot)

- `network.wan`: `proto=pppoe`, `service=digital`, MTU/MRU 1480 (via
  `pppd_options`, so the parent `eth0` keeps MTU 1500), `keepalive=5`,
  `macaddr=3C:52:A1:27:4D:AA` (the ISP binds the account to this MAC), and
  `pppname=pppoe-wan`.
- `network.wan6`: `proto=none` (no IPv6 upstream).
- `network.house`: static `192.168.2.250/24` on **`eth0`** — the house gateway
  + management address, sharing the PPPoE cable. `br-lan` is `eth1`
  (`192.168.3.0/24`), the local wired LAN; the board's AP serves the same
  subnet over Wi-Fi.
- `dhcp.house`: serves `192.168.2.2–249` (the pool the ONT used, so existing
  leases survive), RA/DHCPv6 off.
- Firewall: `house` joins the **lan** zone; the **wan** zone is matched by the
  L3 device `pppoe-wan`, not by the `wan` network name — otherwise, while PPPoE
  is down, fw4 maps the parent `eth0` into the wan zone and black-holes the
  house wire.
- `randomize-wwan-mac` leaves `network.wan` alone when `proto=pppoe` (it would
  otherwise overwrite the cloned ISP MAC every boot).
- `mwan3` is unchanged: it keeps tracking the logical `wan`, whose device is now
  `pppoe-wan`.

## ONT setup (one-cable B, both profiles)

No persistent ONT configuration is needed. Leave the ONT in its normal State A:
PPPoE WAN (`sra1405`/`123456`, service `digital`, untagged), LAN DHCP on, and
both radios on. Do **not** add a Bridge WAN, do not disable the DHCP server, and
do not disable the 5 GHz radio — the helper does the runtime bridge
(`nas1_0` `…:AB`, enslaved in `br0`), the 5 GHz re-MAC (`rai0` `…:AC`), the
PPPoE-only ebtables filter and the `dhcpd` kill. A plain ONT reboot returns it
to A; the next switchwrt boot/hotplug re-upgrades.

The helper needs the ONT admin CLI password + `sys` payload in `/etc/switchwrt`
and the 601 s root-shell window. If it cannot get the shell, B rolls back to A
and the ONT keeps routing — one cable and both Wi-Fi bands still work.

**Cabling:** one cable, switchwrt **`eth0` (WAN port)** → the ONT LAN port that
the helper bridges to `nas1_0` (`eth0.3`, historically the LAN2/bound port).
**`eth1` is the local `192.168.3.0/24` wired LAN** (`br-lan`). The ONT's port
labels are unreliable; if there is no PADO, move the cable to the other LAN
port — the helper's ebtables rules name `eth0.3`, so that is the one that works.

### Subnets

Two LANs, one router; both are routed/NATed over `pppoe-wan` (no double NAT —
the ONT is a bridge):

- **`192.168.2.0/24` — the ONT's L2.** Devices on the ONT's LAN ports and on
  `GNXS-2.4G`/`GNXS-5G` get their DHCP/gateway from switchwrt's `house`
  interface: `.250`, pool `.2-.249`, 5 min leases. `Redmi-Note-11` has a
  per-host 12 h lease so its DHCP client does not drop/re-associate Wi-Fi at
  every 5 min lease expiry (see below).
- **`192.168.3.0/24` — switchwrt's own LAN.** Devices on its `eth1` LAN port
  and the `switchboard-owrt` AP get `.3.1`, pool `.100-.249`, 5 min leases
  (same as the house range, so DHCP option changes reach associated clients
  quickly; roaming between the two subnets always re-leases anyway).

Traffic between the two subnets goes through switchwrt (the `lan` zone forwards),
but L2 broadcast/discovery (mDNS, SSDP, DHCP) does not cross the router. Put
devices that must share a broadcast domain on the same side.

### How the pieces fit

```
          ISP BRAS (a0:36:9f:07:66:6c)
                     |  EPON
             XC220-G3 ONT  (persistent State A; helper bridges at runtime)
       br0: eth0.1-4 + ra0..ra5 + rai0 (…:AC in B); nas1_0 = …:AB
                     |
                     |  one cable: untagged PPPoE + house L2
                     |
   switchwrt eth0 (WAN + house)
   MAC 3C:52:A1:27:4D:AA
   -> pppoe-wan 172.16.72.113
   -> 192.168.2.250/24, DHCP .2-.249, NAT
                     |
        house + ONT 2.4G/5G Wi-Fi clients
```

House Wi-Fi clients associate to the ONT's own `GNXS-2.4G`/`GNXS-5G` APs, reach
`192.168.2.250` through the ONT's `br0`, and are routed/NATed/QoSed by
switchwrt. switchwrt applies SQM, firewall, AdGuardHome and mwan3 to the
internet path; it cannot see per-SSID or LAN↔LAN traffic that the ONT switches
internally.

## Dynamic uplink (P5): opportunistic ONT bridge at boot and on ONT reboot

The `dhcp` image also ships the runtime A→B upgrade. At boot,
`S95ont-uplink` → `/usr/sbin/switchwrt-ont-uplink` waits for `192.168.2.1`,
opens the ONT root shell through the CLI `sys` payload and, only if the 601 s
window is open, applies the runtime ONT changes (re-MAC `nas1_0` to `…:AB`,
enslave it in `br0`, install PPPoE-only ebtables accepts between `eth0.3` and
`nas1_0` so house L2 never reaches the ISP, kill `dhcpd`, then unload
`mt7663_ap`, re-MAC `rai0` to `…:AC` in the ramfs driver `.dat`, reload it and
keep it in `br0`). It then applies the `files-pppoe/99-uplink-pppoe` UCI block
(house `eth0`, `br-lan` `eth1`) and verifies PPPoE, the house LAN/DHCP and the
AP. On any failure it rolls back to DHCP and lets the ONT be the router again.

- No ONT configuration is written; a plain ONT reboot returns State A.
- `hotplug.d/iface/30-ont-uplink` runs the helper again on any `wan` ifup, so
  an ONT reboot in State A upgrades automatically once the ONT serves DHCP
  again — no switchwrt reboot. It exits immediately when the window is closed.
  (In State B the watchdog's own pidfile suppresses it during the rollback, so
  an ONT reboot there still lands in A until the next ONT reboot; same as
  before.)
- A watchdog checks `pppoe-wan` every 15 s. After 2 min without an address it
  reverts switchwrt to DHCP and best-effort undoes the ONT half.
- Re-runnable; `/etc/switchwrt/dynamic-b` marks a verified B. Both profiles use
  the same helper (the `pppoe` image pre-applies the B UCI at first boot).
- One cable: `eth0` is both the PPPoE parent and the house L3 (`192.168.2.250`).
  The ONT's old whole-port `nas1_0 ↔ eth0.3` accept is replaced by
  `0x8863`/`0x8864` only, so the ISP L2 sees PPPoE and nothing else; the ONT's
  own vendor LAN chain keeps house↔house traffic local. The board's LAN socket
  (`eth1`) is free, so `apply_b` keeps it in `br-lan` for the local
  `192.168.3.0/24` wired LAN. Both `99-uplink-pppoe` and `apply_b` ensure
  `br-lan` contains `eth1` and alcove's USB link `eth2` with `uci add_list`
  (rebuilding a scalar `ports` option left by an older `uci set` script);
  `verify_b` logs missing configured ports without rolling back B when the USB
  device is physically absent.
- If the ONT rebuilds `br0` or re-applies its Bridge WAN (e.g. a UI save or a
  Wi-Fi reconfigure), its vendor ebtables can return; the helper re-installs the
  scoped rules on the next upgrade, not between upgrades.
- Dynamic B uses a 5 min house DHCP lease, so clients re-lease quickly after a
  fallback instead of keeping a dead `192.168.2.250` gateway for 12 h.
- One client exception: `Redmi-Note-11` gets a per-host 12 h lease via
  the hostname rule `dhcp.redmihost` in `99-uplink-pppoe` (dnsmasq matches
  any client claiming that DHCP hostname regardless of MAC, on both house and
  lan ranges), plus explicit `dhcp.redmi` / `dhcp.redmi5` entries for its two
  current randomized Android MACs (`f2:9a:60:b5:34:34` on GNXS-2.4G,
  `42:c5:88:d0:96:68` on GNXS-5G). Android 13 on that phone does not renew
  before lease expiry when idle; at expiry it deauthenticates and re-associates
  Wi-Fi and sends a fresh DHCPDISCOVER, so with the 5 min house lease it
  reconnected every 5 min on both GNXS APs. The rest of the house keeps the
  5 min lease. Evidence:
  `evidence/redmi-note-11-dhcp-lease-reconnect-2026-12-25.md`,
  `evidence/redmi-note-11-5ghz-mac-lease-2026-12-28.md` in the XC220 project.
- Clients that leased from the ONT during State A keep gateway `192.168.2.1`
  after the upgrade (the ONT gives static reservations an infinite lease and
  dynamic ones 7200 s). After a verified B the helper adds a runtime default
  route on the ONT via `192.168.2.250`, so `.1` forwards those clients through
  switchwrt; `ont_undo` removes it. An ONT reboot clears the route with B and
  the next upgrade re-adds it.
- Logs: `logread -e ont-uplink`. Manual run (detached, or the watchdog dies
  with the ssh session):
  `ssh root@<lease> 'setsid /usr/sbin/switchwrt-ont-uplink'`.
- A runtime undo restores PPPoE, DHCP, the 2.4 GHz AP and (by reloading
  `mt7663_ap` back to `…:AA`) the 5 GHz AP. If that reload fails, an ONT
  reboot restores it; the common watchdog path (ONT reboot) already does.

## Traffic Monitor (vnStat)

The LuCI **Status → Traffic Monitor** page (`luci-app-vnstat2`) ships with an
empty interface list, so a fresh image showed "No monitored interfaces have
been found". [`94-vnstat-interfaces`](./files/etc/uci-defaults/94-vnstat-interfaces)
seeds it with every interface this image can have:

`br-lan eth0 eth1 pppoe-wan tailscale0 teql0 wlan0 wlan1 usb0`

(`wlan1` is the USB dongle's `wwan` uplink, `usb0` the USB tether; both appear
only when the hardware is plugged in.) The init script adds every configured
name to the database at start and vnstatd re-enables a name once its interface
appears, so a fresh boot monitors `pppoe-wan`/`wlan0` as soon as they exist
without a reload.

The database lives in `/srv/vnstat` (set via `DatabaseDir` in
`/etc/vnstat.conf`) instead of tmpfs `/var/lib/vnstat`, so the graphs keep
their history across reboots — the same SD-card trade-off as
[`96-persistent-logs`](./files/etc/uci-defaults/96-persistent-logs). To drop
history, stop vnstat and delete `/srv/vnstat/vnstat.db`.

## Secrets

[`secrets.yaml`](./secrets.yaml) (sops) holds flat keys. `pppoe` mode uses two
optional ones, and the P5 dynamic uplink uses two more (without them P5 stays
in State A):

```bash
sops machines/switchwrt/secrets.yaml
#   pppoe.username: <ISP PPPoE username>
#   pppoe.password: <ISP PPPoE password>
#   ont.cli_password: <ONT admin CLI password>
#   ont.sys_payload:  <static base64 DES payload from evidence/root-shell-1023.md>
```

The ONT keys grant root on the ONT, so they live only in sops and on the
device under `/etc/switchwrt/` (mode 600), never in the image or argv.

Push everything to a running box (idempotent, re-runnable to rotate a single
value):

```bash
./machines/switchwrt/deploy-secrets.sh root@192.168.2.250   # pppoe mode addr
./machines/switchwrt/deploy-secrets.sh root@192.168.3.1     # dhcp mode / LAN
```

The script decrypts once (one YubiKey touch) and uses `jq` to split the
document, then pipes values over SSH into `/usr/sbin/switchwrt-apply-secrets`;
nothing secret touches either filesystem or any `argv`. In `pppoe` mode it
writes `network.wan.username/password` and brings the WAN up. Without the
PPPoE keys a fresh `pppoe` flash has no WAN until they are supplied (by hand:
`printf 'pppoe_username=...\npppoe_password=...\n' | ssh root@192.168.2.250 switchwrt-apply-secrets`).

## Verifying `pppoe` mode

```bash
ssh root@192.168.2.250 'ubus call network.interface.wan status | grep -E "\"up\"|address"'
# expect "up": true and 172.16.72.113
ssh root@192.168.2.250 'ping -c3 1.1.1.1; mwan3 status | grep "interface wan"'
ssh root@192.168.2.250 'wc -l /tmp/dhcp.leases'   # house clients being served
```

From a house Wi-Fi client, `192.168.2.250` is the gateway and the internet
works. The ONT UI stays reachable at `192.168.2.1`.

## Verifying `dhcp` mode

```bash
# find the lease the ONT gave this box (the MAC is randomized each boot)
ssh root@<lease> 'ip -4 addr show eth0; ip route | head -1'   # default via 192.168.2.1
ssh root@<lease> 'ping -c3 -I eth0 1.1.1.1; mwan3 status | head -2'
ssh root@<lease> 'iwinfo wlan0 info | head -3'   # ch36 HT40 5 GHz
```
Also check the ONT's LAN Settings → Client List shows the house devices
`192.168.2.x` leases.

## Rollback to ONT-routes (`dhcp`) mode

For a **dynamic B** (P5) the watchdog does this on its own: reboot the ONT and
switchwrt falls back to DHCP when the PPPoE session is lost. To force it
immediately, `ssh root@192.168.2.250 ifdown wan` and wait two minutes, or reboot
the ONT. No persistent ONT change is involved.

The `pppoe` profile behaves the same way: its B config is runtime-only on the
ONT, so `ifdown wan` or an ONT reboot drops it back to A/DHCP. Nothing
persistent to undo on the ONT. On switchwrt:
```sh
uci set network.wan.proto=dhcp
uci -q delete network.house
uci -q delete dhcp.house
uci -q delete network.wan.pppname
uci -q delete network.wan.username
uci -q delete network.wan.password
uci commit
reload_config && ifup wan
```
(`eth1` stays in `br-lan`; the `pppoe` block sets it.)

## Troubleshooting notes (learned the hard way, 2026-11-30)

- **PADI sent, no PADO / `Timeout waiting for PADO`.** Almost always the 5 GHz
  AP is on its vendor `…:AA` BSSID (old upgrade, failed reload or manually
  re-enabled radio) and/or `nas1_0` still carries `…:AA`. Confirm from the ONT
  root shell: `brctl showmacs br0 | grep 3c:52:a1:27:4d` — `…:AA` must be a
  *non-local* entry on `eth0.3` (LAN2), never local on `rai0`; `rai0` must be
  `…:AC` (`iwconfig rai0`).
- **PADO received, auth `Login incorrect`.** The WAN MAC is not `…:AA`. The ISP
  binds the account to it; discovery works from any MAC, auth does not.
- **PPPoE up but the house has no internet.** The clients still have a State A
  lease (gateway `192.168.2.1`, the now-bridged ONT). On switchwrt,
  `logread -e dnsmasq | grep "no address range"` + an empty
  `/tmp/dhcp.leases` mean dnsmasq skipped the house range. That is a stale
  `dhcp_check` stamp from the ONT's brief State A window:
  `rm -f /var/run/dnsmasq.*.eth0.dhcp; /etc/init.d/dnsmasq reload` (the helper
  derives the device from `network.house.device`). P5 now does this in
  `verify_b` and checks the generated `dhcp-range=set:house`.
  Evidence: `evidence/wan-no-internet-2026-12-05.md` in the XC220 project.
- **A device still has default gateway `192.168.2.1` after an ONT reboot.**
  The ONT gave it a lease during the State A window; its static reservations
  (e.g. pilab `.8`) get an infinite lease (`dhcp_lease_time = 4294967295`), so
  the client never renews against `.250`. The helper's runtime ONT default
  route via `192.168.2.250` makes `.1` forward it anyway. Check the ONT
  `route -n` for `0.0.0.0 192.168.2.250 ... br0`; if missing, restart the
  helper (or `nmcli connection up` on the client as a temporary workaround).
  Evidence: `evidence/stale-ont-dhcp-lease-2026-12-15.md` in the XC220 project.
- **Wi-Fi clients have an IP but no internet (macOS/Android only).** This is
  the `95-adguardhome-dns` layer: moving dnsmasq to `port=5354` stops it from
  auto-advertising itself as the DHCP DNS server, and OpenWrt's init script only
  emits option 6 for DHCPv6/RA. Linux falls back to MagicDNS and still works;
  macOS refuses to make the service primary without a DNS server, installs only
  an ifscope default route, and every socket says "No route to host"; Android
  loses DNS and its Tailscale control connection. Fix: advertise AGH with
  `uci add_list dhcp.house.dhcp_option='6,192.168.2.250'` and
  `dhcp.lan.dhcp_option='6,192.168.3.1'`, then reload dnsmasq. Both ranges now
  use a 5 min lease, so an already-associated client picks up an option change
  within minutes; roaming between the `.2` GNXS APs and `switchboard-owrt` is a
  subnet change and always re-leases. Evidence:
  `evidence/client-no-internet-dhcp-dns-2026-12-06.md` in the XC220 project.
- **A phone reconnects every few minutes (Redmi Note 11).** The phone's DHCP
  client waits for lease expiry (300 s here) instead of renewing early, then
  re-associates Wi-Fi and sends a fresh DHCPDISCOVER. Give that DHCP hostname a
  longer per-host lease with `dhcp.<name>=host` (`name`, `leasetime`, no `mac`)
  — dnsmasq matches the client-claimed hostname on all ranges, so it survives
  Android's per-SSID randomized MAC changes; add explicit `mac` entries too as
  fallbacks. The house range stays 5 min. Evidence:
  `evidence/redmi-note-11-dhcp-lease-reconnect-2026-12-25.md` and
  `evidence/redmi-note-11-5ghz-mac-lease-2026-12-28.md` in the XC220 project.
- **Which physical ONT port is LAN1 vs LAN2 is not reliably labelled.** Bind
  one in the UI, watch for PPPoE; if no PADO, the WAN cable is on the other
  port — rebind. (The bound port is `eth0.3`; the ebtables accept rule
  `nas1_0 ↔ eth0.3` confirms it.)
- **switchwrt unreachable after a half-applied change.** A newly added
  interface needs `reload_config` before `ifup`. Recover over switchwrt's LAN
  side (`ssh -J <host-on-LAN> root@192.168.3.1`) or power-cycle — the committed
  config comes up correctly on boot.
- **The ONT root shell** (read-only diagnostics: `brctl`, `ebtables`,
  `ifconfig`) lives on `:1023` only within ~601 s of an ONT reboot; see
  `research-root/tools/cli_sys_enc.py` + `rsh.py`.
- **`reboot` can hang on this board.** The SoC's WIP TF-A has no PSCI
  `SYSTEM_RESET`, so switchwrt shuts services down but does not reset. The
  hardware watchdog eventually resets it (the NixOS `switchboard` config uses
  the same workaround with `echo c > /proc/sysrq-trigger`). Wait it out; a power
  cycle is always safe. Do not interpret the hang as a failed P5 upgrade.
- **LuCI warns "Legacy rules detected" on Status → Firewall (nftables).** A
  false positive: `mwan3` still marks packets through the iptables-nft shim
  (the official package has no nftables backend), so its rules show up in
  `iptables-save` even though they are nftables rules. There are no actual
  legacy rules (`/proc/net/ip_tables_names` is empty). The image's
  [`97-luci-legacy-warning`](./files/etc/uci-defaults/97-luci-legacy-warning)
  patches the minified view to only warn when the dump did not come from the
  nft shim (`(nf_tables)`); a LuCI bump that changes the minified text makes
  the patch a no-op and the warning returns.
