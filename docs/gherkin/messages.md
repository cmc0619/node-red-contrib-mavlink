# Message and state functions

[All nodes](README.md) · [Shared functions](README.md#shared-functions-to-check-first)

## In

| Behavior | Where to reuse it |
| --- | --- |
| Select the sender, recipient, name, unknown IDs and trust level | [SubscriptionRegistry.subscribe, matches, dispatch](../../lib/connection/subscriptions.js). Match before handing a private message to each subscriber. A blank name selection with Show unknown enabled accepts both kinds. |
| Preserve a subscriber's independent bytes and numeric values | [deepCopy](../../lib/connection/clone.js) handles buffers, typed arrays and nested fields. A JSON round trip loses numeric information. |
| Apply field selection, rate limits and change comparison | [MavlinkInNode, onDecoded, parseRateLimit, withoutTimestamps](../../nodes/mavlink-in.js). Compare against the last delivered values per sender and message. An ignored update cannot become the comparison baseline. |
| Decode wire fields and surface unknown bytes | [createWire, extractFields](../../lib/connection/wire.js). In consumes the decoded field names. It does not unpack the frame again. |

## Build

| Behavior | Where to reuse it |
| --- | --- |
| Populate the editor from a dialect | [registerDialectCatalogRoute](../../lib/metadata/admin-catalog.js) and [catalogMessagesFromBundle](../../lib/metadata/messages-list.js) supply the list used by [the Build editor](../../nodes/mavlink-build.html). |
| Select definitions | [dialectForTier](../../lib/addressing/dialect.js) distinguishes a preview using a bundled or custom profile from a wire delivery using the connection. |
| Merge saved fields and overrides, preserve constants and convert 64-bit integers | [MavlinkBuildNode and its local execute](../../nodes/mavlink-build.js). Triggered and periodic delivery share this path. The preview wraps the frame in `msg.payload.message`. |
| Interpret wire types or compose a command | [typeInfo, is64BitKind](../../lib/codec/types.js) describe field types. [buildCarrier, scaleLatLon, scaleLocalMetres](../../lib/command/carrier.js) serve higher-level commands. Build itself takes raw wire coordinates. |

## Out

| Behavior | Where to reuse it |
| --- | --- |
| Read the three accepted input shapes | [resolveMessage](../../nodes/mavlink-out.js) chooses the Build envelope first, then a present topic, then a bare frame. Omit topic entirely for the last shape. |
| Submit a prepared frame | [Connection.send](../../lib/connection/runtime.js) handles identity, packing and queue acceptance. Keep routing options at the root. The message's own target fields are part of its payload. |
| Schedule or select a route | [OutboundQueue.enqueue and dequeue](../../lib/connection/queue.js) own priority and coalescing. [endpointFor and endpointsForBroadcast](../../lib/connection/peer-table.js) own learned routes. |
| Surface a send failure | [onActionInput and failInput](../../lib/delivery/index.js) report a failed submission. Out has no command acknowledgement transaction. |

## State

| Behavior | Where to reuse it |
| --- | --- |
| Snapshot or listen | [MavlinkStateNode](../../nodes/mavlink-state.js) chooses the mode. [snapshotPeers, createStateFeed, recordFor](../../lib/state/index.js) handle filters, event selection and record shape. |
| Interpret telemetry | [projectComponent, projectPosition, projectGps, projectBattery, projectHome and sectionAges](../../lib/connection/peer-table.js) own units, missing values and freshness. Use the public projection rather than exposing live components. |
| Track transitions and text | [ingestHeartbeat, emitChanged and ingestStatustext](../../lib/connection/peer-table.js) distinguish initial observations, later changes and text. |
| Resolve a mode name | [modeNameFor](../../lib/vehicle/modes.js) is shared by snapshots and feed transitions. Preserve the numeric mode alongside a resolved name. |
