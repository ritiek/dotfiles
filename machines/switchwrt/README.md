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

- SSH: key-only dropbear, keys baked from [`files/etc/dropbear/authorized_keys`](./files/etc/dropbear/authorized_keys).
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
After a reflash, push secrets (below). Everything else — network, firewall,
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

| Mode | Who is the house router | switchwrt WAN (`eth0`) | ONT role |
|------|-------------------------|------------------------|----------|
| **`dhcp`** (default) | the ONT | DHCP client on `192.168.2.0/24` | routes + PPPoE |
| **`pppoe`** | **switchwrt** | PPPoE with the cloned ISP MAC | dumb L2 bridge |

`dhcp` is the original, unchanged behaviour — the image ships `files/` verbatim
and is byte-identical to before this knob existed.

`pppoe` additionally ships one first-boot script,
[`files-pppoe/99-uplink-pppoe`](./files-pppoe/99-uplink-pppoe), which rewrites
the WAN to PPPoE and makes switchwrt route the ONT's LAN. Read that file's
header — it is the authoritative description of the ONT-side requirements and
the cabling.

Flipping modes is a one-word edit in `flake.nix` plus a rebuild/flash. Nothing
else changes; `dhcp` stays the default so an ordinary reflash is never
surprised into bridge mode.

**Deployed on 2026-11-30:** `dhcp` (State A — the ONT dials PPPoE and serves
DHCP + both radios, this box is a plain DHCP client). The board still runs an
SD image that was flashed in `pppoe` mode; the same state was then applied by
hand over SSH. The shipped `dhcp` image now reproduces it exactly:
`97-wifi-ap` selects 5 GHz (ch36/HT40), and
[`92-uplink-lan-port`](./files/etc/uci-defaults/92-uplink-lan-port) leaves
`eth1` out of `br-lan` and `wan6` inert, because `eth1` is on the ONT's house
L2 and a second DHCP server there would race the ONT's. ONT side (persistent):
PPPoE WAN with the ISP account from sops (`pppoe.username` /
`pppoe.password`), service `digital`, untagged, LAN DHCP on, both
radios on. See `research-root/evidence/dynamic-uplink-P2-2026-11-30.md` in the
decrypt-XC220-G3 project.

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
- `network.house`: static `192.168.2.250/24` on **`eth1`** (the board's LAN
  socket) — the house gateway + management address. `br-lan`'s wired port
  (`eth1`) is removed, so switchwrt's own `192.168.3.0/24` LAN is served only
  over its Wi-Fi AP in this mode.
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

## ONT setup for `pppoe` mode (TP-Link XC220-G3)

The ONT has **two** LAN ports. All of the following is persistent and done from
its WebUI with the low-privilege `user` account (`http://192.168.2.1`, Advanced
→ Network). The full narrative — why each step is needed and every failure mode
hit while deploying — is in the research tree (outside this repo, which holds
credentials and is not committed):
`research-root/evidence/bridge-mode-DEPLOYED-2026-11-30.md` under the
decrypt-XC220-G3 project.

1. **LAN Settings → untick "DHCP Server".** Otherwise house clients keep getting
   `192.168.2.1` as their gateway and bypass switchwrt.
2. **Internet →** delete the `pppoe_gpon_0_0` WAN (a second untagged WAN is
   rejected with error 85629), then **Add**:
   - Connection Type **Bridge**, Service Type **Internet**, VLAN **off**.
   - Interface Binding **LAN2 only**, "Disable DHCP service for the bound
     LAN(s)" ticked.
   - MAC Clone → **Use Custom MAC Address** `3C:52:A1:27:4D:AB` (any value other
     than `…:AA`). The vendor bridge otherwise clones `…:AA` onto `nas1_0`,
     colliding with switchwrt's cloned ISP MAC.
3. **Keep the 5 GHz AP off `…:AA`.** Its vendor BSSID is the ISP WAN MAC
   `3C:52:A1:27:4D:AA`; while `rai0` is in `br0` with that address, the bridge
   keeps `…:AA` as a local FDB entry and swallows every PADO reply meant for
   switchwrt. Disabling the *SSID* is not enough. The manual WebUI path disables
   the *radio*:
   ```js
   $.dm.set({ oid: 'DEV2_WIFI_RADIO', data: { enable: 0, stack: '2,0,0,0,0,0' } })
   ```
   The P5 helper instead reloads the 5 GHz driver with `MacAddress=…:AC` and
   keeps `rai0` in `br0`; see "Dynamic uplink" below. 2.4 GHz
   (`GNXS-2.4G-179C64`) is unaffected either way.

**Cabling:** switchwrt **`eth0` (WAN port)** → the ONT port bound as LAN2;
switchwrt **`eth1` (LAN port)** → the other (unbound) ONT port. The two ONT
ports are interchangeable — bind whichever one `eth0` is plugged into.

### How the pieces fit

```
          ISP BRAS (a0:36:9f:07:66:6c)
                     |  EPON
             XC220-G3 ONT  (bridge WAN; nas1_0 = 3C:52:A1:27:4D:AB)
     LAN2 bound into bridge |        | LAN1 unbound + ra0..ra5 (GNXS-2.4G)
                            |        | + rai0 (GNXS-5G in B)
   switchwrt eth0 (WAN)     |        | switchwrt eth1 (house)
   MAC 3C:52:A1:27:4D:AA    |        | 192.168.2.250/24, DHCP .2-.249, NAT
   -> pppoe-wan 172.16.72.113                 |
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
enslave it in `br0`, install the ebtables isolation, kill `dhcpd`, then unload
`mt7663_ap`, re-MAC `rai0` to `…:AC` in the ramfs driver `.dat`, reload it and
keep it in `br0`). It then applies the `files-pppoe/99-uplink-pppoe` UCI block and
verifies PPPoE, the house LAN/DHCP and the AP. On any failure it rolls back to
DHCP and lets the ONT be the router again.

- No ONT configuration is written; a plain ONT reboot returns State A.
- `hotplug.d/iface/30-ont-uplink` runs the helper again on any `wan` ifup, so
  an ONT reboot in State A upgrades automatically once the ONT serves DHCP
  again — no switchwrt reboot. It exits immediately when the window is closed.
  (In State B the watchdog's own pidfile suppresses it during the rollback, so
  an ONT reboot there still lands in A until the next ONT reboot; same as
  before.)
- A watchdog checks `pppoe-wan` every 15 s. After 2 min without an address it
  reverts switchwrt to DHCP and best-effort undoes the ONT half.
- Re-runnable and marked with `/etc/switchwrt/dynamic-b`. The static `pppoe`
  image has no marker, so P5 stays idle there.
- Dynamic B uses a 5 min house DHCP lease, so clients re-lease quickly after a
  fallback instead of keeping a dead `192.168.2.250` gateway for 12 h.
- Logs: `logread -e ont-uplink`. Manual run (detached, or the watchdog dies
  with the ssh session):
  `ssh root@<lease> 'setsid /usr/sbin/switchwrt-ont-uplink'`.
- A runtime undo restores PPPoE, DHCP, the 2.4 GHz AP and (by reloading
  `mt7663_ap` back to `…:AA`) the 5 GHz AP. If that reload fails, an ONT
  reboot restores it; the common watchdog path (ONT reboot) already does.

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

For a **static `pppoe`** deployment:

1. **ONT:** delete the Bridge WAN; re-add PPPoE (the ISP account from sops, service
   `digital`, MTU 1480, untagged); re-enable the 5 GHz radio
   (`$.dm.set` with `enable: 1`, stack `2,...`); re-enable the LAN DHCP server.
2. **switchwrt:** flash the `uplinkMode = "dhcp"` image, or by hand:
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
   (Re-add `eth1` to `br-lan`'s `ports` if you want the wired LAN port back.)

## Troubleshooting notes (learned the hard way, 2026-11-30)

- **PADI sent, no PADO / `Timeout waiting for PADO`.** Almost always the 5 GHz
  AP is on its vendor `…:AA` BSSID (old upgrade, failed reload or manually
  re-enabled radio) and/or `nas1_0` still carries `…:AA`. Confirm from the ONT
  root shell: `brctl showmacs br0 | grep 3c:52:a1:27:4d` — `…:AA` must be a
  *non-local* entry on the LAN2 port, never local on `rai0`; `rai0` must be
  `…:AC` (`iwconfig rai0`).
- **PADO received, auth `Login incorrect`.** The WAN MAC is not `…:AA`. The ISP
  binds the account to it; discovery works from any MAC, auth does not.
- **PPPoE up but the house has no internet.** The clients still have a State A
  lease (gateway `192.168.2.1`, the now-bridged ONT). On switchwrt,
  `logread -e dnsmasq | grep "no address range"` + an empty
  `/tmp/dhcp.leases` mean dnsmasq skipped the house range. That is a stale
  `dhcp_check` stamp from the ONT's brief State A window:
  `rm -f /var/run/dnsmasq.*.eth1.dhcp; /etc/init.d/dnsmasq reload`. P5 now
  does this in `verify_b` and checks the generated `dhcp-range=set:house`.
  Evidence: `evidence/wan-no-internet-2026-12-05.md` in the XC220 project.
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
