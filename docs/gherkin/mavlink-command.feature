Feature: mavlink-command distinguishes acknowledgement from completion
  Continue carries the command on Build and Send, or the outcome record after a wait.
  Status carries outcome fields at the message root.

  Background:
    Given the selected vehicle is system 7 component 1

  Scenario Outline: Preview opposing presets for the same command
    Given the <preset> preset uses Build with COMMAND_LONG
    When I trigger the node with msg.payload equal to {}
    Then Continue carries COMMAND_LONG with command 400 and param1 <value>
    And Status reports result "built" and commandId 400
    And no command is sent

    Examples:
      | preset | value |
      | Arm    | 1     |
      | Disarm | 0     |

  Scenario: Send an advanced command with a per-message frame
    Given Advanced selects command 195 with COMMAND_INT and Send
    And the configured frame is 0 and parameter 7 is 20
    When msg.mavFrame is 3 and msg.payload is {"5":40.25,"6":-75.5,"7":35,"target":{"sysid":8,"compid":1}}
    Then system 8 component 1 receives COMMAND_INT with command 195, frame 3, x 402500000, y -755000000 and z 35
    And Continue carries the sent command
    And Status reports result "sent" without waiting for an acknowledgement

  Scenario: Resolve a flight mode by name
    Given Set Mode uses Send with COMMAND_LONG and base mode 0
    And the ArduPilot Copter profile supplies the flight modes because the vehicle advertised none
    When msg.payload is {"mode":"GUIDED"}
    Then the vehicle receives command 176 with param1 1 and param2 4

  Scenario: A companion sends to its own autopilot
    Given Send and confirm uses a companion identity on system 9
    When I trigger Run Prearm Checks
    Then command 401 targets system 9 component 1
    When system 9 component 1 acknowledges command 401 with ACCEPTED
    Then Status reports result "accepted", resultCode 0 and confirmedBy "ack"
    And Continue carries the same record
    And the record makes no claim that prearm checks passed

  Scenario: Preserve the vehicle's rejection
    Given Arm uses Send and confirm
    When I trigger Arm and the target returns COMMAND_ACK for command 400 with result 2 and result_param2 17
    Then Status reports result "denied", resultCode 2 and resultParam2 17
    And Continue emits nothing

  Scenario: Temporary rejection and silence share a retry limit
    Given Run Prearm Checks uses Send and confirm with one retry
    When the first request receives TEMPORARILY_REJECTED and the second receives no reply before timeout
    Then the vehicle has received command 401 twice
    And Status reports result "unconfirmed" and retries 1
    And Continue emits nothing with Continue chain if unconfirmed disabled

  Scenario: Mission Start is issued only once
    Given Mission Start uses Send and confirm with three retries configured
    And Continue chain if unconfirmed is enabled
    When I trigger it and the acknowledgement window expires in silence
    Then the vehicle has received command 300 once
    And Status reports result "unconfirmed" and retries 0
    And Continue carries that record

  Scenario: State confirms a command whose acknowledgement was lost
    Given Arm uses Send and confirm with zero retries
    When I trigger Arm and the target reports armed before the acknowledgement window expires
    And no COMMAND_ACK arrives by the deadline
    Then Status reports result "accepted", confirmedBy "state" and resultCode null
    And Continue carries that record

  Scenario: Wait for the component that answered
    Given Arm uses Send and await completion addressed to system 7 component 0
    And system 7 component 1 reports disarmed
    When I trigger Arm and component 1 acknowledges command 400 with ACCEPTED
    Then Continue remains silent
    When component 1 reports armed within the completion window
    Then Status reports result "accepted" and confirmedBy "state"
    And Continue carries that record

  Scenario: Acceptance alone does not complete an observable action
    Given Arm uses Send and await completion
    When the vehicle accepts the command but reports disarmed until the completion deadline
    Then Status reports result "timeout" and resultCode null
    And Continue emits nothing

  Scenario: Replace a pending wait
    Given Run Prearm Checks is waiting for an acknowledgement
    When I trigger the same node again
    Then Status reports result "cancelled" and detail "superseded" for the first request
    And only the new request can continue on a subsequent acceptance

  Scenario: Suppress a command
    Given Arm uses Send
    When msg.payload is false
    Then no command is sent and neither output fires
