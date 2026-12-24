# Node-RED editor behavior and functions

[Editor scenarios](editor.feature) · [All nodes](README.md) · [Visual references](../screenshots/)

Read the scenario for the decision the user is making. Use the screenshots for layout. To check a change manually, start with a fresh node, change the controlling field, then click **Done** and reopen it. For saved choices, also try the reverse direction. Opening an existing configuration and changing a parent selection are different actions.

## Shared controls

Look in [the shared editor resource](../../resources/mavlink-editor.js) under `RED.mavlink` first.

| Question | Existing functions | What matters to the user |
| --- | --- | --- |
| Which connection or dialect is required? | `buildTierDialectDefaults`, `connectionDefault`, `applyBuildTierRowVisibility` | A local preview can work offline. A wire delivery gets its dialect from the link. |
| Which sender can I choose? | `hasIdentityChoice`, `fillIdentitySelect`, `refreshIdentitySelect` | Count eligible identities. A one-choice menu adds no decision. |
| Where will the action go? | `applyCompanionTargetVisibility`, `validateTargetSystem`, `validateSingleTargetComponent` | A companion has an implied vehicle. A payload device can still need an explicit component. |
| What happens when another choice changes? | `dependentSelect`, `refreshOptionSelect` | Reopen a valid saved choice intact. A deliberate parent change can reset the child to the first available choice. |
| Which values should the editor check? | `ownDialogField`, `liveOr`, `whenShown`, `oneOf`, `validateIntRange`, `validateRange` | Use the current dialog's selections. An inactive option should not leave an unrelated validation error. |
| How should a generated form remember edits? | `paramControl`, `syncSavedFromDom` | A cleared field and an explicit zero mean different things. Verify both after a redraw and after reopening. |

## Where each dialog applies those controls

These are local functions in the linked files. Change the shared behavior at its owner and keep node-specific decisions in the dialog.

| Dialog | Existing function or hook | Decision |
| --- | --- | --- |
| [Local Identity](../../nodes/mavlink-local-identity.html) | `applyRole`, `applyVisibility` | Role presets and derived system IDs |
| [Vehicle](../../nodes/mavlink-vehicle.html) | `populateDialects`, `populateComponents`, `populateRevisions` | Primary dialect, included definitions and revisions |
| [Connection](../../nodes/mavlink-connection.html) | `refreshTransportRows` | Network, swarm and serial settings |
| [Health](../../nodes/mavlink-health.html) | `refreshIdentityRow`, `oneditsave` | Clear a stale identity when changing links |
| [In](../../nodes/mavlink-in.html) | `refreshMessageOptions`, `refreshChangedFieldsRow`, `oneditsave` | Message lists and change comparison |
| [Build](../../nodes/mavlink-build.html) | `updateVisibility`, `refreshFieldForm`, `syncSavedFieldsFromDom` | Select the source of definitions and preserve edits |
| [Out](../../nodes/mavlink-out.html) | `oneditprepare` with [fillBandSelect](../../resources/mavlink-editor.js) | Offer only the user-selectable queue bands |
| [State](../../nodes/mavlink-state.html) | `refreshRows` | Snapshot filters or event selection |
| [Command](../../nodes/mavlink-command.html) | `refreshVisibility`, `waitsOnAck`, `applyMode` | Target, acknowledgement settings and preset versus advanced controls |
| [Move](../../nodes/mavlink-move.html) | `refreshActionOptions`, `refreshDeliveryOptions`, `moveRowVisibility` | Vehicle capabilities and movement axes |
| [Param](../../nodes/mavlink-param.html) | `applyActionRows`, `refreshVisibility` | Action choices for echo confirmation and list collection |
| [Mission](../../nodes/mavlink-mission.html) | `refreshRows`, `refreshVisibility` | Upload items, sequence selection and delivery |
| [Payload](../../nodes/mavlink-payload.html) | `refreshVisibility`, `refreshFields`, `applyCarrier` | Device, verb, command path and frame |
| [System](../../nodes/mavlink-system.html) | `refreshOperations`, `refreshRows` | Service-specific path, log and restore inputs |
| [Fan-out](../../nodes/mavlink-fanout.html) | `refreshVisibility`, `oneditsave` | Eligible execution modes, selection and member rows |
| [Formation](../../nodes/mavlink-formation.html) | `refreshAnchorRows` | Fixed coordinates or a leader and promotion policy |

For the Node-RED editor's validation and save order, see [design decisions 14.24–14.43](../../DESIGN.md#1424--1443-node-red-editor-facts).
