# MAVLink dialect seed

One stamped gzip blob plus a tiny pointer:

```text
seed/active.json                              → { "file": "mavlink-YYYY-MM-DD-<sha>.seed.gz", "stamp": "…" }
seed/mavlink-2026-12-11-3c74ee3.seed.gz       → gunzip → JSON (NOTICE, manifest, XML sources)
```

Runtime reads `active.json`, gunzips that file once, and compiles the dialects a
profile actually uses (`lib/metadata/bundled.js`). The blob ships XML, not compiled
bundles: XML is ~10x smaller, because every bundle would otherwise embed its own copy
of `common.xml`.

Compiled dialects are cached under `<userDir>/mavlink/compiled/`. Nothing expires on
its own. Use **Rebuild dialect** in the Vehicle editor to clear the cache and
recompile from the current seed on the next load.

A seed selection must still exist in the current manifest, even if the compiled
bundle is cached. Upstream removed `ualberta.xml`. Before upgrading, switch
`ualberta` selections, including component dialects, to a previously downloaded
catalog revision that contains the file. Check the profile's **Version** picker
for dated revisions.

PX4 v1.18.0 uses message 514 with a 54-byte payload and CRC_EXTRA 197.
Upstream commit `a01db89` adds a field and changes the checksum, so this release
uses the preceding MAVLink revision. To regenerate the same XML snapshot, run

```bash
npm run generate-seed -- --ref 3c74ee39f7312995fab26d5ecbf9152c200788dc
# or offline from a mavlink checkout:
node scripts/generate-seed.js --source-dir /path/to/mavlink
```

The **Refresh MAVLink seed** GitHub Action (`.github/workflows/refresh-mavlink-seed.yml`)
runs on demand (`workflow_dispatch`, optional `ref`): it regenerates from
`mavlink/mavlink`, runs the full test suite against the fresh seed, and commits the
result straight to the branch it ran on. The stamp is the fetch date plus the commit,
so a run on a later day writes a new blob even when upstream has not moved.

---

# Parameter-definition seed

The same shape, a second payload:

```text
seed/params-active.json                       → { "file": "param-defs-YYYY-MM-DD-<hash>.seed.gz", "stamp": …, "sources": […] }
seed/param-defs-2026-12-11-82bc95c.seed.gz    → gunzip → JSON, firmware → vehicle → { ID: def }
```

Runtime reads the pointer, gunzips once on first lookup, and keys on the Vehicle
Profile's **firmware** and **vehicleFamily** (`lib/param/seed.js`). The same
parameter id genuinely differs between stacks — `RC1_MIN` is microseconds
800–1500 on PX4 and PWM 800–2200 on ArduPilot — so serving one firmware's
metadata under the other is a wrong answer, not a near miss. An unknown or
generic vehicle gets the union of every document for that firmware: listing a
parameter the vehicle lacks costs a failed read, while hiding one it has cannot
be recovered from inside the editor.

The seed preserves each vehicle document separately. A profile's downloaded
definitions override the shipped values by parameter ID. To replace an older
download, open **Vehicle Profile → Advanced**, check **Param defs URL**, and
click **Update**. A package upgrade leaves these downloads in place.

Regenerate:

```bash
npm run generate-param-seed
```

ArduPilot publishes per-vehicle `apm.pdef.json` files on autotest.ardupilot.org.
The generator and the Vehicle editor use the same
[PX4 v1.18.0 XML](https://artifacts.px4.io/Firmware/v1.18.0/_general/parameters.xml).
When changing the target PX4 release, update both URLs before regenerating.
The unversioned XML can lag the stable release.
