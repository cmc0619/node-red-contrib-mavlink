# SITL lab — agent playbook

How to bring up the Docker lab and run `examples/sitl/` efficiently.
Human-oriented detail lives in [`README.md`](README.md); design intent in
[`DESIGN.md` §13–§14](../DESIGN.md).

**Live results:** each suite run closes the previous open GitHub Issue labeled
`sitl-results`, publishes the new curated table in a new `sitl-results` issue,
and does not open a results-only PR. See [`../testing.md`](../testing.md).

## Do this, not that

| Do | Don’t |
|----|--------|
| Use the official prebuilt AP binary (Dockerfile already does) | `waf copter` / clone ArduPilot in the image (~40 min in nested Docker) |
| `docker compose --profile sitl --profile nodered up -d --build` | Hunt for a standalone Node-RED if Compose can host it |
| TCP example 19: `docker compose --profile tcp up -d --build` (AP `:5760`, PX4 `:5770`) | Expect TCP on the default UDP sitl fleet — it never publishes `:5760` |
| Recreate `nodered` after pulling package changes on `main` (`docker compose --profile nodered up -d --force-recreate nodered`) | Leave a long-lived `nrc-nodered` up across `git pull` — `/data` keeps the install from container start (`install-and-start.sh`), so runtime can still be on the old `sysids` CSV while flows already use `members` |
| Wait for HEARTBEATs, then `node sitl/run-example-suite.js` | Deploy all example flows at once (UDP bind exclusivity) |
| Post curated verdicts to a **GitHub Issue** (`sitl-results`) | Open a docs PR that only updates `testing.md` / results JSON |
| Close the previous `sitl-results` issue after posting | Leave a trail of open result issues |
| Load `copter.parm` + `ap-logging.parm` (entrypoint default) | Run bare `arducopter` without autotest defaults → ARM DENIED |
| Write harness JSON under `/tmp/` (default) | Commit `sitl/example-suite-results.json` |

## Cold start (cloud / nested Docker VM)

```bash
# If docker missing: install Engine + compose plugin, then:
sudo mkdir -p /etc/docker
echo '{"storage-driver":"vfs"}' | sudo tee /etc/docker/daemon.json
# no systemd → sudo dockerd & ; chmod 666 /var/run/docker.sock

cd sitl
docker compose --profile sitl --profile nodered up -d --build
```

- AP image (`nrc-mavlink-ap-sitl:local`): [Dockerfile.ardupilot](Dockerfile.ardupilot)
  pins the official `linux/amd64` binary and its matching defaults. Compose mounts
  [params/copter.parm](params/copter.parm) over the image copy. When updating
  Copter, compare this file with the pinned tag's `Tools/autotest/default_params/copter.parm`.
- PX4: official `px4io/px4-sitl` digest in `docker-compose.yml` (no local compile).
- Node-RED: host network, editor `http://127.0.0.1:1880`, package bind-mounted
  from repo root via `nodered/install-and-start.sh`.

Ready when:

```bash
docker compose --profile sitl --profile nodered ps
docker logs nrc-ap-1 2>&1 | grep -E 'udpclient|Loaded defaults'
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:1880   # 200
```

Expect AP log: `out=udpclient:172.…:14550` and
`Loaded defaults from /params/copter.parm,/params/ap-logging.parm`.

## Optional PX4 arming helpers

On a fresh SIH image, set once per container (at least `nrc-px4-11`):

```bash
docker exec nrc-px4-11 sh -lc \
  'cd /opt/px4 && ./bin/px4-param set MAV_0_BROADCAST 1 \
   && ./bin/px4-param set COM_RCL_EXCEPT 7 \
   && ./bin/px4-param set COM_ARM_MAG_STR 0'
```

Multi-instance containers use `/tmp/px4-sock-<i>`; `px4-param` may say
“server not running” if the wrong socket is selected — prefer instance 0
(`nrc-px4-11`) for single-vehicle examples.

## Run the example suite

From **repo root** (not `sitl/`):

```bash
node sitl/run-example-suite.js --out /tmp/sitl-example-suite-results.json
# subset:
node sitl/run-example-suite.js --only 01,10,17
```

Harness: **docker-restarts the vehicle fleet** (AP 1–5, PX4 11–15, companions
20/21 — not `nrc-nodered`) before each non-SKIP example, waits for GPS/EKF
settle (`SITL_FLEET_SETTLE_MS`, default 8s), re-applies PX4 lab helpers, then
deploys one `examples/sitl/*.json` → enable debug→console → fire injects →
**poll** `docker logs nrc-nodered` until a *specialized* `verdictFrom` `PASS`
(or `PROFILE.readyWhen`) capped by `waitMs` (a max wait, not a fixed sleep;
generic `results: …` PASS does not early-exit — first ack is not “done”;
`SITL_READY_POLL_MS`, default 500) → write JSON under `/tmp/` (default). Example
**38** (signing) targets companion AP sysid 20: harness sends `SETUP_SIGNING` with
`sha256(hunter11)` and injects `{ signingPassphrase: "hunter11" }` on Admin API
deploy (`hunter11` is a joke lab passphrase, not a secret). Example **19** (TCP)
is **SKIP** unless `docker compose --profile tcp` has published host `:5760`.


Before each example the harness selectively `docker restart`s containers named by
`PROFILE.restart` (`none` / `ap-1` / `ap-12` / `ap-2` / `ap-fleet` / `px4-1` /
`fleet`). Examples are numbered in that run order so `restart: none` batches
skip settle. Override with `SITL_RESTART=fleet`. See `examples/sitl/README.md`.

Force-disarm alone does **not** reset AGL; without the fleet restart, a prior
takeoff leaves sysid 1 airborne and the next `NAV_TAKEOFF` returns
`MAV_RESULT_DENIED` (resultCode 4).

**Admin-API deploy traps (examples must serialize what the editor would fill):**

- `mavlink-param` confirm/collect: always ship `"timeout": "…"`. Omitted →
  `Number(undefined)` → immediate `setTimeout` → fake echo/list timeout.
- `mavlink-mission` upload injects: `msg.payload` must be `{"items":[…]}`, not a
  bare array (`resolveItems` only reads `.items`).
- `ap-home-ready` **requests** `HOME_POSITION` (GET_HOME + REQUEST_MESSAGE 242);
  a passive wait misses home after `restart: none` when the vehicle already
  published once.

### Targeted Move measurements (#175 / #179)

```bash
# AP :14550 + PX4 :14560; writes under /tmp/nrc-move-179-*/ (mode 0600).
# Restarts are your job — free those UDP binds first (stop any suite run).
node sitl/measure-move-179.js
```

Probes stream-replace halt visibility, AP yaw-only, GUID_TIMEOUT one-shot brake,
PX4 OFFBOARD rate/silence (`COM_OF_LOSS_T`), and yaw+yaw_rate on both stacks.
Findings land in `DESIGN.md` §14 — do not commit the JSON.

### Capabilities probe (#299 / §14.82)

```bash
# AP :14550 + PX4 :14560; writes /tmp/nrc-cap-299-*/capabilities-299-results.json
node sitl/measure-capabilities-299.js
```

Passive `AUTOPILOT_VERSION` window, then `MAV_CMD_REQUEST_MESSAGE` (512) for msg 148.
Records capability bits on both stacks.

### Offset Steer stream walk (§14.100-stream)

```bash
# AP :14550 only; GUIDED+arm+takeoff then 5 Hz LOCAL_OFFSET_NED z=+2 m for 3 s.
# Writes /tmp/nrc-offset-stream-*/offset-stream-results.json
node sitl/measure-offset-stream.js
```

Confirms repeating offset streams walk the vehicle — validates the Stream withhold in
the Move editor.

### Swarm multicast / subnet broadcast (§14.133)

```bash
cd sitl && docker compose --profile mcast up -d --build
# Stop fleet containers that bind :14550 first if needed.
node sitl/measure-swarm-mcast.js   # from host — ap-mcast-41 uses network_mode: host
```

Probes group membership, broadcast arm, loopback, self-echo filter, and PX4 subnet
broadcast. See `sitl/scripts/entrypoint-ap-mcast.sh` for the full brief.

### TCP lab (1 AP + 1 PX4)

```bash
cd sitl && docker compose --profile tcp up -d --build
# Host ports: AP TCP 5760 (nrc-ap-tcp-1), PX4 TCP 5770 (socat → PX4 UDP 18570)
node sitl/run-example-suite.js --only 19
```

- **AP** — SITL default SERIAL0 TCP server (`entrypoint-ap-tcp.sh`). Matches
  example 19 (`mode=tcp`, `127.0.0.1:5760`).
- **PX4** — official `px4io` GCS mavlink is UDP-only; `entrypoint-px4-tcp.sh`
  keeps localhost UDP and `nrc-px4-tcp-bridge` (alpine/socat) publishes TCP
  `:5770`. Safe alongside the UDP sitl fleet (different published ports).

### Verification-debt queue (post-1.0)

```bash
# 14.79-SITL, 14.98.5, 14.108-loiter — writes /tmp/nrc-vdebt-*/
node sitl/measure-verification-debt.js
# Single probe: VDEBT_PROBE=14.108-heading node sitl/measure-verification-debt.js
```

### Peer-table enrichment while airborne (§8)

```bash
# Same ports; writes /tmp/nrc-peer-table-*/peer-table-results.json
node sitl/measure-peer-table.js
```

Asserts every DESIGN.md §8 field (identity, armed/mode, endpoints, position,
GPS, battery, home, section freshness, snapshot projection; AUTOPILOT_VERSION /
STATUSTEXT best-effort) on AP GUIDED + PX4 OFFBOARD after takeoff and a short
velocity tour. Suite example **26** is the thinner flow-level State snapshot
regression (`run-example-suite.js --only 26`).

### Post results (no PR)

```bash
# 1) Curate PASS/PARTIAL/FAIL/SKIP from the JSON (do not trust auto-status blindly).
# 2) Open a new issue:
gh issue create --label sitl-results \
  --title "SITL suite results — run N" \
  --body-file /tmp/sitl-run-N.md
# 3) Close the previous open sitl-results issue:
gh issue list --label sitl-results --state open
gh issue close <prior> --comment "Superseded by #<new>"
```

Attach or paste a short summary table in the issue body. Keep the full JSON
local or paste a collapsed `<details>` block — do not land it in git.

**Harness JSON field names (do not invent aliases):** each
`results[]` row exposes `status` (`PASS`/`PARTIAL`/`FAIL`/`SKIP`) and
`reason` (curated note). There is no `verdict` or `note` key on the row —
rendering `e.verdict` into the Status column prints `undefined` for every
row while Reason still looks fine (#290). Map explicitly:

```js
const rows = results.map((e) => {
  const num = String(e.file).match(/^(\d+)/)[1];
  return `| ${num} | \`${e.file}\` | ${e.status} | ${e.reason || ""} |`;
});
```

**Example 02 after #287:** a green run on pre-#287 `main` still measures the
node-side fence gate. Once #287 merges, the PX4 fence leg fails loud from the
vehicle (`MAV_MISSION_UNSUPPORTED` ack or transfer deadline), and the
tightened `verdictFrom` predicate expects that shape — the first post-merge
full suite is the end-to-end confirmation of the vehicle-judges refactor.

### Harness auto-verdict traps

- Example **21** historically false-PASS'd on the word “timeout” in node names;
  verdict now requires the takeoff record's `result: 'timeout'` (Command Complete;
  ack silence is `unconfirmed` and does not count).
- Example **32**: kill must land mid-run; late kill → all-accepted aggregate.
- Examples **05/06**: many `sent` lines → look for `NAMED_VALUE_FLOAT` specifically.
- Example **03**: bad upload must fail validation; empty success is not fail-loud.
- Example **28**: PX4 packed `DO_SET_MODE` (196608) — expect `temporarily_rejected`
  with `retries >= 1` (AP arm never returns result `(1)` on this firmware).
- Example **38**: needs `SETUP_SIGNING` + Admin credentials before deploy; verdict
  wants arm `accepted` and debug `trusted flag` → `true` (not merely “sign” in the log).
- Example **07**: needs `ap-home-ready` (HOME_POSITION) or AP GLOBAL_INT home FAILs.
- Example **08**: AP param is `LOIT_SPEED_MS` (no `WPNAV_SPEED` on Copter 4.7.0).
- Example **25**: inherit PASS is resolved `target.sysid === 2` (prep `ap-arm-ready-2`).
- Examples **34/35**: formation + takeoff need `ap-arm-ready-fleet`; **35** wait is long
  (sphere pitch steps + peel land). Verdict keys on named debug tags (`line status`,
  `s0 status`…`land status`), not a generic succeeded count.
- Example **11**: list collect then index-read — verdict needs `list status` + `index assert`
  both `succeeded` (wire shape: `param_index ≥ 0`, empty `param_id`).
- Example **12**: PARAM_SET fan-out — `fanout status` succeeded with `count: 5` (subset
  fleets also report succeeded; count is required).
- Example **13**: PX4 list — `list status` + `list assert` (known ids present).
- Example **14**: matching `ap set` / `px4 set` succeeded **and** `ap wrong status`
  `unconfirmed` (crossed bytewise on AP; reason `stalled at param …`); matching-only
  would not prove the override rung.
- Example **15**: `known set status` succeeded (LOIT_SPEED_MS) **then** `unknown set status`
  `unconfirmed`, stalled at param `WPNAV_SPEED` (dead peer alone must not PASS).
- Examples **16–18**: Payload on **sysid 31 / 14570** (`nrc-ap-payload-31`). Vocabulary is
  DESIGN §14.163: **16** needs `aim`/`mode`/`roi set`/`roi clear` all `accepted`; **17**
  photo `accepted` **and** video start/stop `denied`|`failed` (§14.128); **18**
  `manager status` `sent` — "unconfirmed" is implied and must not appear on the badge.

## Port / sysid map (quick)

| Fleet | Sysids | Bind (Node-RED) | Vehicle → host |
|-------|--------|-----------------|----------------|
| AP GCS | 1–5 | `0.0.0.0:14550` | udpclient → `14550` |
| PX4 GCS | 11–15 | `0.0.0.0:14560` | mavlink `-o 14560` |
| AP companion | 20 | `0.0.0.0:14540` | udpclient → `14540` |
| PX4 companion | 21 | `0.0.0.0:14542` | mavlink → `14542` |
| AP payload | 31 | `0.0.0.0:14570` | udpclient → `14570` (`--gimbal`) |

Directed commands use the Connection peer table (reply to HEARTBEAT source).
`remotePort` 14551/14561 is pre-peer fallback only.

This is a **star, not a bus**: every AP vehicle dials in and owns its own return
path. `target_system = 0` therefore has to be written once per learned peer —
Connection does that — and a single send to `remotePort` reaches nobody.

## Takeoff / GUIDED / fan-out arm

AP `NAV_TAKEOFF` needs GUIDED **and** a vehicle on the ground. Examples **20/21**
set GUIDED **before** arm (cold SITL often DENYs armed STABILIZE→GUIDED).
Harness prep `ap-guided-1` polls until HEARTBEAT shows GUIDED **and** a
probe arm succeeds (EKF position — often ~30–40 s after docker restart), then
force-disarms for the example’s own arm step.

Examples **31/32/33** arm sysids 1–5 with `delivery=confirm`, where the first
`DENIED` fails the aggregate, so they use prep `ap-arm-ready-fleet`: probe-arm
each in turn until it succeeds, then force-disarm. Do **not** reach for a bigger
`SITL_FLEET_SETTLE_MS` instead — peers come back within seconds while arm stays
`DENIED` (“Gyros inconsistent”) for another 20–40 s, and that interval is not a
constant. Example **10** deliberately has no prep: it is `delivery=send`, so
nothing waits on an ACK and no verdict depends on anyone arming.

If takeoff or arm is still DENIED (`resultCode: 4`), check that the fleet
restart ran and the matching arm-ready prep confirmed — do not reintroduce a
source build, and do not rely on force-disarm to clear altitude.

## Param echo types

Copter-4.7 removed `ARMING_CHECK` (`PARAM_ERROR`); example 13 uses
`ARMING_OPTIONS` as `MAV_PARAM_TYPE_INT32`. A REAL32-typed set of an int param
writes float bit patterns; echo-confirm then times out.

## Fixture tests (no Docker)

```bash
node --test test/sitl/*.test.js
```

Pins prebuilt URL, amd64 platform, `udpclient`, and `--defaults
copter.parm,ap-logging.parm`. Ordinary package CI does **not** run the
12-vehicle lab.

## Tear down

```bash
cd sitl && docker compose --profile sitl --profile nodered down
```
