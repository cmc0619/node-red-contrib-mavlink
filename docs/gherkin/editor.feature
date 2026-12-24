Feature: Configure MAVLink nodes in the Node-RED editor
  I want to see the choices that matter for the task I have selected.
  I want a problem to be visible while editing and my choices to survive reopening.
  Each example begins in a fresh dialog with other required settings valid.

  Rule: Show the settings that determine how a message will be delivered

    Scenario: Prepare a message offline and then choose a link
      Given I open a new Build node
      When I select Build delivery and the common dialect
      Then I see Dialect without a Vehicle Profile or Connection selector
      When I choose the Vehicle Profile option in Dialect
      Then the Vehicle Profile selector appears and requires a selection
      When I select a profile and switch Delivery to Send
      Then Connection is required
      And the separate Dialect and Vehicle Profile selectors are hidden

    Scenario: Ask for a sender only when there is a choice
      Given I open Command with Delivery set to Send
      When I select a connection whose only identity is "station"
      Then the Identity selector is hidden
      When I switch to a connection with "station" and "camera" as its two identities
      Then Identity offers both "station" and "camera"
      When I choose "camera", click Done and reopen the node
      Then "camera" is still selected

    Scenario: Changing Health to a single-identity link removes a stale choice
      Given Health uses a link with two identities and I have selected "camera"
      When I choose another link whose only identity is "station"
      Then the Identity selector disappears
      When I click Done and reopen Health
      Then only the new link is selected and the Identity selector stays hidden
      And the exported Health configuration no longer refers to "camera"

    Scenario: A companion can address a payload device on its own vehicle
      Given a connection with a companion as its only local identity
      When I edit Command on that connection with Delivery set to Send
      Then Target sysid and Target compid are hidden
      When I edit Payload on the same connection to send a camera command
      Then Target sysid is hidden and Target compid remains selectable

    Scenario: An acknowledgement needs a single target
      Given Command uses a ground station and a preset that supports confirmation
      And Delivery is Send and Target sysid is 0
      When I change Delivery to Send & confirm
      Then the editor flags Target sysid as invalid
      And ACK timeout and Max retries are visible
      When I set Target sysid to 7
      Then the target error clears
      When I switch Delivery back to Send
      Then ACK timeout and Max retries are hidden

  Rule: Restrict dependent controls to meaningful choices

    Scenario Outline: Offer parameter actions that match the requested result
      Given I open Param
      When I select "<delivery>" in Delivery
      Then Action offers exactly "<actions>"
      And "<first>" is selected

      Examples:
        | delivery                 | actions                         | first        |
        | Request list and collect | Request list                    | Request list |
        | Send and echo-confirm    | Read one, Set one               | Read one     |
        | Build                    | Read one, Set one, Request list | Read one     |

    Scenario: Open a saved action without resetting it to the first option
      Given Param uses Send and echo-confirm
      When I choose Set one, complete the required fields and click Done
      And I reopen the node
      Then Action still shows Set one and the saved value is available to edit

    Scenario: Broadcast addresses every active vehicle
      Given I open Fan-out with Send delivery and Sequential execution
      When I change Execution to Broadcast
      Then the only Selection is All active vehicles
      And the member list, member filters and inter-member interval are hidden
      When I change Delivery to Build
      Then the only Execution is Sequential
      And the only Selection is Explicit sysid list
      And the member list is visible without a Connection selector

    Scenario: Omit a redundant payload choice
      Given I open Payload
      When I choose Gripper
      Then I do not have to select a verb or a gimbal path
      When I choose Gimbal and select Aim
      Then I can choose the path for the aim request

    Scenario: Reveal only the movement axes I intend to command
      Given I open Move for a Copter and select Steer
      And the position and velocity groups are off
      When I enable velocity
      Then I can edit the three velocity components without position fields
      When I also enable position
      Then I can edit position and velocity together
      When I turn velocity off
      Then the velocity fields disappear and the position fields remain

  Rule: Make the selected operation clear in the dialog

    Scenario Outline: Show the endpoint settings for one transport
      Given I open Connection
      When I choose <transport>
      Then I see <visible>
      And the editor hides <hidden>

      Examples:
        | transport | visible                                     | hidden                                 |
        | UDP       | bind, remote and swarm address fields       | serial path and baud rate              |
        | TCP       | bind and remote address fields              | swarm address, serial path and baud rate |
        | Serial    | serial path and baud rate                   | bind, remote and swarm address fields  |

    Scenario: Derive a companion's system ID from its vehicle
      Given I edit a Local Identity with a custom system ID
      When I choose the companion role
      Then the editable system ID disappears
      And I see an explanation of where the companion gets its IDs
      When I return to the custom role
      Then I can enter my own system ID again

    Scenario: A profile offers only useful component dialects
      Given I create a Vehicle Profile using the bundled ardupilotmega dialect
      When I inspect the available component dialects
      Then common is absent because the primary dialect already includes it
      When I change the primary dialect to common
      Then ardupilotmega is available as an additional component

    Scenario: Choose between a snapshot and a stream of events
      Given I open State in Snapshot mode
      When I switch to Feed
      Then I see the event choices instead of Filter sysid and Filter compid
      When I switch back to Snapshot
      Then both filters reappear and the event choices disappear

    Scenario: Show only the mission input for the requested operation
      Given I open Mission
      When I select Upload
      Then I see Items (JSON) without Current sequence
      When I select Set current
      Then I see Current sequence without Items (JSON)
      When I select Download
      Then both fields are hidden

    Scenario: Switch from an onboard log to a selective restore
      Given I open System
      When I choose to download a log
      Then I see Log id without a file path
      When I switch to Files
      Then I see Path without Log id
      When I switch to Backup and choose Restore
      Then I can choose the sections to restore and the parameter encoding
      When I choose Backup instead of Restore
      Then section selection disappears and parameter encoding remains available

    Scenario: Choose how a formation is anchored
      Given I open Formation
      When I select Fixed position
      Then I see Latitude, Longitude and Altitude without leader settings
      When I select Leader vehicle position
      Then I see Leader sysid and Promote on loss instead of fixed coordinates

  Rule: Save the values I chose and flag mistakes while I can correct them

    Scenario: Reopen a cleaned message list
      Given I open In with a connection that knows HEARTBEAT and ATTITUDE
      When I add HEARTBEAT, a blank row, ATTITUDE and a second HEARTBEAT
      And I click Done and reopen the node
      Then Messages contains HEARTBEAT followed by ATTITUDE exactly once each

    Scenario: A hidden comparison field cannot invalidate my flow
      Given I open In and enable Changed only
      When I enter "roll,,pitch" in Compare fields
      Then the editor flags the empty field name
      When I disable Changed only
      Then Compare fields is hidden and the invalid list no longer blocks the node
      When I enable Changed only and enter "roll,pitch"
      Then Compare fields is valid

    Scenario: Preserve an explicit zero when editing a message
      Given I open Build with the common dialect and REQUEST_DATA_STREAM
      When I set start_stop to 0 and req_message_rate to 5
      And I complete the other required fields, click Done and reopen the node
      Then start_stop still shows 0 and req_message_rate still shows 5

    Scenario: Keep the selected queue band through a round trip
      Given I open a new Out node
      When I inspect Default band
      Then Control (2) is selected
      And the choices are Emergency (0), Control (2), Streaming (3) and Bulk (4)
      When I select Bulk (4), choose a connection, click Done and reopen the node
      Then Default band still shows Bulk (4)
