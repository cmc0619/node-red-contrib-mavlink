# MAVLink behavior by node

Start with the question in the middle column. Each feature describes the input a user controls and the result they can observe in the editor, in a flow or on a test link. The last column points to the functions that already do the work.

**Changing the editor?** Start with the [shared UI scenarios](editor.feature) and [editor function guide](editor.md). They cover choices, visibility, validation and what survives saving across all 16 nodes. See [screenshots](../screenshots/) for visual reference.

| Node | What should happen? | Existing functions |
| --- | --- | --- |
| [Local Identity](mavlink-local-identity.feature) | Which sender appears on the link? | [Identity](configuration.md#local-identity) |
| [Vehicle Profile](mavlink-vehicle.feature) | Which messages and defaults does my profile supply? | [Profile](configuration.md#vehicle-profile) |
| [Connection](mavlink-connection.feature) | Where do frames go and which traffic reaches my flow? | [Link](configuration.md#connection) |
| [Health](mavlink-health.feature) | What happens when my flow stops renewing its lease? | [Heartbeats](configuration.md#health) |
| [In](mavlink-in.feature) | Which messages reach Debug, and what fields survive? | [Receive](messages.md#in) |
| [Build](mavlink-build.feature) | What will this input produce before I send anything? | [Compose](messages.md#build) |
| [Out](mavlink-out.feature) | Which message, identity and route will Out use? | [Send](messages.md#out) |
| [State](mavlink-state.feature) | What has the vehicle reported and what changed? | [Observe](messages.md#state) |
| [Command](mavlink-command.feature) | What counts as acceptance or completion? | [Commands](delivery.md#mavlink-command) |
| [Move](mavlink-move.feature) | What motion does a request produce, and when does it stop? | [Movement](operations.md#move) |
| [Param](mavlink-param.feature) | Which parameter values are read, written or returned? | [Parameters](delivery.md#mavlink-param) |
| [Mission](mavlink-mission.feature) | How do I transfer a plan or change the current item? | [Plans](delivery.md#mavlink-mission) |
| [Payload](mavlink-payload.feature) | How do I address and operate a payload device? | [Devices](delivery.md#mavlink-payload) |
| [System](mavlink-system.feature) | What comes back from a log, file or backup operation? | [Services](operations.md#system) |
| [Fanout](mavlink-fanout.feature) | Which vehicles receive an action and which succeed? | [Groups](operations.md#fan-out) |
| [Formation](mavlink-formation.feature) | Which position is assigned to each member? | [Geometry](operations.md#formation) |

## Picking up a change after a break

1. Read the relevant feature and the [message override table](../msg-payload-overrides.md). State the example in terms of input and expected output before reading the implementation.
2. Check the linked functions and the shared functions below. Follow the current source before introducing a helper. Some functions are private to their module. Extend their owner when that is where the behavior belongs.
3. If the example, code and [design decisions](../../DESIGN.md) disagree, show the smallest conflicting input and both outcomes. Resolve which outcome is intended before editing the example. A passing test alone cannot decide that.
4. Change examples when the intended behavior changes. Move function pointers when the code moves. A refactor that preserves the output should leave the scenario intact.

## Reading the examples

- Each scenario starts fresh. Each row under Examples is a separate run. Within a scenario, messages arrive in the stated order. Times are relative to the first input unless specified.
- Use a simulated vehicle or an isolated test link for wire examples. Only the listed fields matter unless the scenario says “exactly”. Supply ordinary valid values for other required fields. Addresses such as 7.1 and 7/1 mean system 7, component 1.
- In Debug, show the complete message. Continue is the first output and Status the second on two-output nodes. Status fields such as `result` sit at the message root. An editor badge is a separate observation.
- A local send can succeed before a vehicle answers. Check which of preview, transmission, acknowledgement and observed completion the scenario promises.
- These files are for people and future coding sessions. They have no step runner, CI job or dependency on the automated tests. Internal measurements such as copy counts belong outside the behavior examples.

## Shared functions to check first

| Need | Existing owner and decision |
| --- | --- |
| Choose a payload override | [valueFrom, firstDefined, isBlank](../../lib/addressing/resolve.js). Use `valueFrom` when only undefined inherits. Use `firstDefined` to skip blank fields while keeping zero. |
| Resolve a vehicle, target and dialect | [resolveDeliveryContext](../../lib/addressing/delivery-context.js), [resolveActionTarget](../../lib/addressing/resolve.js) and [dialectForTier](../../lib/addressing/dialect.js). Use the action path for action nodes. Raw Out routes a prepared frame separately. |
| Handle triggers and failures | [onActionInput, shouldSuppress, failInput](../../lib/delivery/index.js). A payload of boolean false suppresses an action. Other falsy values are distinct. |
| Report outcomes | [makeStatusRecord, applyActionStatus, completeBuild](../../lib/delivery/index.js). Keep flow records, editor badges and Build payloads distinct. |
| Send a command | [mergeParams](../../lib/command/merge-params.js) and [buildCarrier](../../lib/command/carrier.js) own the parameter overlay and LONG/INT layout. |
| Wait for a reply or a state change | [ackWaiterFor, settleAck](../../lib/command/ack.js) handle protocol replies. [checkCompletion, waitForCompletion](../../lib/command/completion.js) evaluate vehicle state. |
| Coordinate multi-step operations | [LockRegistry.acquire](../../lib/delivery/lock.js) owns exclusion. [Transfer](../../lib/delivery/transfer.js) owns step timers, retries and cancellation for its subclasses. [inFlightTracker](../../lib/delivery/index.js) tracks runs across close. |
| Validate editor fields | [RED.mavlink.validateUint8, validateIntRange, validateRange, applyBuildTierRowVisibility](../../resources/mavlink-editor.js). Keep deploy-time constraints in the editor. The driver trusts flow input. |
