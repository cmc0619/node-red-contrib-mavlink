# Configuration and health functions

Start with the feature for the expected result. Follow the source links below to find the existing implementation. Names beginning with an underscore and functions nested in an editor belong to that file. Use the public entry point when calling from another node.

## [Local identity](mavlink-local-identity.feature)

| Task | Existing owner |
| --- | --- |
| Suggest source IDs and heartbeat fields when the role changes | [Local identity editor](../../nodes/mavlink-local-identity.html) uses `preset` and `applyRole`. `companionRoleValidator` checks whether a companion is already bound. |
| Obtain the source address | [MavlinkLocalIdentityNode](../../nodes/mavlink-local-identity.js) provides `bindVehicleSysid` and `getIdentity`. GCS and custom keep fixed addresses. Companions use the bound vehicle's system ID. |
| Catch duplicate wire addresses during editing | [Shared editor helpers](../../resources/mavlink-editor.js) provide `identityWireIds` and `duplicateBoundIdentity`. Compare resolved pairs, including the derived companion system. |
| Select a sender for an action | On the [Connection node](../../nodes/mavlink-connection.js) use `resolveIdentityId` for the saved identity reference and `resolveSourceIds` for its numeric wire address. |
| Advertise a component | [getHeartbeatFields](../../nodes/mavlink-local-identity.js) supplies the role's enum names. [identitySnapshot](../../nodes/mavlink-connection.js) resolves them in the selected dialect. [HeartbeatScheduler](../../lib/connection/heartbeat.js) owns the interval and `buildHeartbeat` supplies the frame. |

## [Vehicle profile](mavlink-vehicle.feature)

| Task | Existing owner |
| --- | --- |
| Read the deployed profile | [MavlinkVehicleNode](../../nodes/mavlink-vehicle.js) exposes `getDefaults` and `getDialect`. The latter preserves a compilation failure for the caller. |
| Address a command | Use [resolveDeliveryContext](../../lib/addressing/delivery-context.js) for the action. [resolveActionTarget](../../lib/addressing/resolve.js) owns the precedence of the message target, identity role, node settings and profile. |
| List dialects and revisions | [XmlCatalog](../../lib/metadata/xml-catalog.js) supplies `update`, `list` and `dialectLibrary`. [Vehicle editor](../../nodes/mavlink-vehicle.html) uses `populateRevisions` and `populateComponents` for the available choices. |
| Compile a seed or a snapshot with component dialects | [resolveDialect](../../lib/vehicle/index.js) reads `dialectPicks` and delegates mixed selections to `resolveDialectSet`. The [bundle loader](../../lib/metadata/bundled.js) owns `compileProfile` and `clearCompiledCache`. [compileXml](../../lib/metadata/compile.js) owns include order and message conflicts. |
| Interpret flight modes | [Vehicle modes](../../lib/vehicle/modes.js) provides `modeNameFor`, `modeNumberFor` and `setModeParams` for the selected firmware and family. |
| Find parameter definitions | [defsFor](../../lib/param/seed.js) selects the vehicle document and uses `unionSafe` for unknown ArduPilot families. [readParamDefs and updateParamDefs](../../lib/param/defs.js) own profile-specific files. The [editor](../../nodes/mavlink-vehicle.html) suggests a URL through `paramDefsUrlFor`. |

## [Connection](mavlink-connection.feature)

| Task | Existing owner |
| --- | --- |
| Configure and reopen a link | [MavlinkConnectionNode](../../nodes/mavlink-connection.js) handles disabled links and `buildTransportConfig`. [createTransport](../../lib/connection/transport/index.js) chooses UDP, TCP or serial. [Connection](../../lib/connection/runtime.js) owns `start`, `_scheduleReconnect` and `close`. |
| Subscribe to incoming traffic | Use [Connection.subscribe](../../lib/connection/runtime.js). `_onFrame` excludes local echoes, checks the signing verdict and limits peer learning to CRC-verified frames. [SubscriptionRegistry.dispatch](../../lib/connection/subscriptions.js) applies `matches` before giving each caller its own copy. |
| Track or look up a vehicle | [PeerTable](../../lib/connection/peer-table.js) owns `update`, `sweep`, `getComponent` and `snapshot`. State consumers can use the existing events and projections. |
| Send a message with the right priority and route | [Connection.send](../../lib/connection/runtime.js) queues the frame. [OutboundQueue](../../lib/connection/queue.js) owns `enqueue` and `dequeue`. The connection's `_pump` uses [endpointFor and endpointsForBroadcast](../../lib/connection/peer-table.js) to select destinations. |
| Configure signing and interpret trust | [buildSigning](../../nodes/mavlink-connection.js) reads link credentials. [SigningState](../../lib/connection/signing.js) owns `acceptInbound` and `nextOutboundTimestamp`. [createWire](../../lib/connection/wire.js) owns encoding and decoding, including `signFrame`. |

## [Health](mavlink-health.feature)

| Task | Existing owner |
| --- | --- |
| Process a health assertion | [MavlinkHealthNode](../../nodes/mavlink-health.js) reads `health` and `ttl_s`. [onActionInput](../../lib/delivery/index.js) handles suppression and failures. `makeStatusRecord` stamps the node type. |
| Renew, cancel or expire a lease | [Connection.assertHealth](../../lib/connection/runtime.js) owns one deadline per identity on that connection. [onHealthExpired](../../nodes/mavlink-connection.js) returns the unsubscribe function for the node's close handler. |
| Pause or resume heartbeat emission | [HeartbeatScheduler._beat](../../lib/connection/heartbeat.js) checks the current health at each interval. All flows share this schedule. |
