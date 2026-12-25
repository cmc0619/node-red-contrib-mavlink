# Movement, fleet operations and onboard services

All four nodes use [onActionInput and makeStatusRecord](../../lib/delivery/index.js) for suppression and status formatting. Fan-out, Formation and System also use `inFlightTracker` there to cancel outstanding runs on close. Move has a repeating stream and a command waiter with their own stop and cancel behavior.

## [Move](mavlink-move.feature)

| Capability | Where to look | What to reuse |
| --- | --- | --- |
| Select a recipient and delivery | [MavlinkMoveNode, deliverCommand, deliverSetpoint](../../nodes/mavlink-move.js) | [resolveDeliveryContext](../../lib/addressing/delivery-context.js) resolves addressing. [valueFrom](../../lib/addressing/resolve.js) gives an input override precedence over the saved field. |
| Go to, Turn and Speed | [buildRepositionMessage](../../lib/move/reposition.js), [buildTurnMessage](../../lib/move/turn.js), [buildSpeedMessage](../../lib/move/speed.js) | Each supplies its command parameters to [buildCommandInt or buildCommandLong](../../lib/command/carrier.js). Formation uses the same reposition builder. |
| Confirm a command | [confirmCommand](../../nodes/mavlink-move.js) | [awaitAckWithBadge and settleAck](../../lib/command/ack.js) handle progress, retries and terminal records. Move passes the relative-turn flag as `noAutoRetry`. |
| Steer and streamed Go to | [setpointFor](../../nodes/mavlink-move.js) | [frameForReference, frameForAltRef and deriveSteerMode](../../lib/move/action.js) supply [buildMoveMessage and maskFor](../../lib/move/index.js) with the frame and enabled vectors. |
| Attitude and manual sticks | [buildAttitudeMessage and quaternionFromEuler](../../lib/move/attitude.js), [buildManualMessage and axis](../../lib/move/manual.js) | Attitude uses the same [degreesToRadians](../../lib/move/frames.js) as Go to. Manual alone scales sticks by 1000. |
| Start, replace, stop or expire a stream | [deliverSetpoint, stopStream and completeExpiry](../../nodes/mavlink-move.js) | [createMoveStream and buildStopMessage](../../lib/move/index.js) own cadence and braking. Fan-out consults the same [streamLocks](../../lib/delivery/lock.js) for competing sends. |

## [Fan-out](mavlink-fanout.feature)

| Capability | Where to look | What to reuse |
| --- | --- | --- |
| Select members and preview offline | [unwrapPayload, selectionFrom, configMembersFor and buildListStub](../../nodes/mavlink-fanout.js) | [selectFanoutMembers](../../lib/fanout/index.js) reads either the explicit Build list or the Connection's peers. Formation shares `isActive` and `autopilotComponent`. |
| Apply offsets and patches | [memberPatchTargets, offsetPatch, memberMessage and retarget](../../lib/fanout/index.js) | [offsetLatLon](../../lib/formation/index.js) converts global metre offsets. Raw patches already use wire units. |
| Schedule or broadcast | [executeFanout, executeSequential and executeBroadcast](../../lib/fanout/index.js) | The sequential path owns spacing, concurrency and skipped members. The broadcast path constructs one packet. Both feed `reportAggregate`, also used by Formation. |
| Match responses | [classifyMessage, confirmAckMember, confirmParamMember and confirmBroadcastAck](../../lib/fanout/index.js) | [ackWaiterFor and ackAddressedTo](../../lib/command/ack.js) cover individual commands and ACK attribution. `awaitReply` handles the echo and broadcast collection windows. |

## [Formation](mavlink-formation.feature)

| Capability | Where to look | What to reuse |
| --- | --- | --- |
| Choose the anchor, heading and pitch | [resolveAnchor, resolveLeader, canAnchor and resolvePitch](../../nodes/mavlink-formation.js) | Promotion uses [Fan-out's peer selection predicates](../../lib/fanout/index.js). The selected leader reserves the first slot and receives no command. |
| Place the six shapes | [formationTargets, slotOffsets, bodyToNed and offsetLatLon](../../lib/formation/index.js) | The geometry returns absolute coordinates in degrees and metres. [scaleLatLon](../../lib/command/carrier.js) converts degrees to integer command fields. |
| Deliver follower positions | [MavlinkFormationNode](../../nodes/mavlink-formation.js) | [buildRepositionMessage](../../lib/move/reposition.js) supplies one base command. [executeFanout and reportAggregate](../../lib/fanout/index.js) apply member coordinates, send sequentially and report the run. |

## [System](mavlink-system.feature)

| Capability | Where to look | What to reuse |
| --- | --- | --- |
| Start and cancel a service | [runSingle, createSingleMachine, machineOptions and runMachine](../../nodes/mavlink-system.js) | Each protocol owns its lock. Its transfer builds on [Transfer](../../lib/delivery/transfer.js) for subscriptions and bounded waits. |
| List and retrieve logs | [LogList](../../lib/log/list.js), [LogDownload](../../lib/log/download.js) | [LogTransfer](../../lib/log/transfer.js) shares retry and end-of-transfer handling. Only `LogDownload` needs byte ranges. |
| List, download and upload files | [FtpMachine and parseDirectoryRecord](../../lib/ftp/machine.js) | Directory backup and restore reuse individual FTP operations. [buildRequest and decodePayload](../../lib/ftp/items.js) own packet encoding and decoding. |
| Back up and restore sections | [runBundle, sectionsFor, bundleMachine and resolvedEncoding](../../nodes/mavlink-system.js) | Reuse [ParamBackup and ParamRestore](../../lib/param/backup.js), [MissionDownload](../../lib/mission/download.js) and [MissionUpload](../../lib/mission/upload.js) for fence and rally, and [FtpMachine](../../lib/ftp/machine.js) for files. |
| Report full, partial or failed runs | [backupOutcome, restoreOutcome, finish, successMessage and statusFields](../../nodes/mavlink-system.js) | The outcome functions retain section failures. The output functions keep large data on Continue and compact records on Status. |
