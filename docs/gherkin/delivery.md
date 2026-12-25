# Command, mission, parameter and payload delivery

The features describe what a flow or vehicle sees. The links below locate the existing implementation for each behavior. The key distinction is what counts as an answer. A camera command can use the same acknowledgement as Arm. A parameter write needs an echo. A mission upload needs an exchange driven by the vehicle.

## Shared behavior

| Capability | Existing source and reuse |
| --- | --- |
| Hold an action, preview a message, report a fault | [onActionInput, shouldSuppress, completeBuild, makeStatusRecord, failInput](../../lib/delivery/index.js) handle the false trigger, Build outputs and common error reporting for all four nodes. Each node supplies the content of its own record. |
| Resolve the destination and source | [resolveDeliveryContext](../../lib/addressing/delivery-context.js) separates profile-based Build from a connected send. Companion addressing normally selects the autopilot. Payload keeps the device component selectable. |
| Send a command and wait | [awaitAckWithBadge, AckWaiter, settleAck](../../lib/command/ack.js) match COMMAND_ACK, display progress, handle retries and route terminal outcomes for Command and command-backed Payload actions. [cancelSlot](../../lib/command/ack.js) also lets Param replace an active wait. |
| Exchange several messages | [Transfer.start, _step, _onTimeout, _settle](../../lib/delivery/transfer.js) manage subscriptions, retry windows and cleanup for Mission and Param. Each protocol decides which replies advance the exchange. |

## [mavlink-command](mavlink-command.feature)

| Capability | Existing source and reuse |
| --- | --- |
| Select a preset or advanced command | [resolveCommand and getParams](../../nodes/mavlink-command.js) combine [getPreset and buildParamArray](../../lib/command/presets.js) with [mergeParams](../../lib/command/merge-params.js). Presets identify fixed slots, editable slots and commands that forbid automatic retransmission. |
| Resolve a mode name | [modeContext and applyModeName](../../nodes/mavlink-command.js) pass the target and profile to [setModeParams](../../lib/vehicle/modes.js). Numeric message parameters take precedence over the name. |
| Build or send the selected carrier | [buildCarrierMessage and handleInput](../../nodes/mavlink-command.js) use [resolveFrame, intCoordKinds and buildCarrier](../../lib/command/carrier.js). Payload also uses this carrier builder. The frame override is msg.mavFrame here and msg.payload.mavFrame on Payload. |
| Confirm, continue on silence, or await state | [confirmTier and pollCompletion](../../nodes/mavlink-command.js) use the shared acknowledgement path. [checkCompletion and waitForCompletion](../../lib/command/completion.js) distinguish observed state after a lost acknowledgement from a deadline after acceptance. |

## [mavlink-mission](mavlink-mission.feature)

| Capability | Existing source and reuse |
| --- | --- |
| Preview a plan | [buildPlan](../../nodes/mavlink-mission.js) uses [missionTypeValue](../../lib/mission/types.js) through the input handler and the same [buildCount, buildItemInt, buildRequestList, buildClearAll and buildSetCurrent](../../lib/mission/items.js) used for transmission. |
| Run one transfer per connection, target and plan | [confirmTier and record](../../nodes/mavlink-mission.js) use [createMachine](../../lib/mission/index.js) and [LockRegistry.acquire](../../lib/delivery/lock.js). [MissionTransfer](../../lib/mission/transfer.js) adds reply attribution, mission type matching and rejection records to Transfer. |
| Download | [MissionDownload._onCount, _onItem, _finish and canonicalItem](../../lib/mission/download.js) turn integer coordinates back into degrees for global frames. Empty and populated lists share the closing acknowledgement. |
| Upload | [MissionUpload._answer, _expectingAck and _onAck](../../lib/mission/upload.js) follow the requested sequence and format and count distinct replies. [buildItem and buildItemInt](../../lib/mission/items.js) encode the two formats. |
| Clear or select | [MissionClear._onMessage](../../lib/mission/clear.js) reads MISSION_ACK. [MissionSetCurrent._onMessage](../../lib/mission/set-current.js) waits for the selected sequence in MISSION_CURRENT. |

## [mavlink-param](mavlink-param.feature)

| Capability | Existing source and reuse |
| --- | --- |
| Find parameter definitions | [registerMavlinkParam](../../nodes/mavlink-param.js) combines [defsFor](../../lib/param/seed.js) with [readParamDefs and updateParamDefs](../../lib/param/defs.js) for the [editor](../../nodes/mavlink-param.html). Downloaded entries override matching shipped names. |
| Build or send a read, write or list request | [requestFrom and bandFor](../../nodes/mavlink-param.js) select fields and send priority. [resolveParamEncoding and buildParamMessage](../../lib/param/index.js) resolve the encoding and construct requests. [paramValueToWire and paramValueFromWire](../../lib/codec/param-union.js) preserve bytewise integer values in the float slot. |
| Read one or confirm one write | [ParamRead and ParamRestore](../../lib/param/backup.js) use [matchesParamReadReply and matchesParamEcho](../../lib/param/index.js). A one-item restore handles a write. The [wait function](../../nodes/mavlink-param.js) returns the confirmed request for a write and decoded vehicle data for a read. |
| Collect a table | [ParamBackup._onMessage](../../lib/param/backup.js) keeps the same [createParamListCollector](../../lib/param/index.js) across retries. The collector replaces duplicates by index and returns the complete list in index order. |

## [mavlink-payload](mavlink-payload.feature)

| Capability | Existing source and reuse |
| --- | --- |
| Select a device, action and path | [MavlinkPayloadNode and enumsForFields](../../nodes/mavlink-payload.js) use [recipeFor, fieldMetaFromBundle, carrierMattersFor and buildPayloadMessage](../../lib/payload/index.js). The [editor](../../nodes/mavlink-payload.html) and builder use the same field assignments for cameras, gimbals, servos, relays, grippers, winches and parachutes. |
| Take pictures and issue device commands | [captureSequence, buildFromRecipe and commandBacked](../../lib/payload/index.js) assign a per-camera single-shot number and pass command slots to [buildCarrier](../../lib/command/carrier.js). [awaitAck](../../nodes/mavlink-payload.js) uses the shared command wait only for command-backed verbs. |
| Aim by angles, rates or attitude | [buildFromRecipe and slotValue](../../lib/payload/index.js) preserve unused angles or rates as NaN. The attitude message reuses Move’s [degreesToRadians](../../lib/move/frames.js) and [quaternionFromEuler](../../lib/move/attitude.js). Message paths finish on send. |
