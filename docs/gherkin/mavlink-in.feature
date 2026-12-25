Feature: Choose what reaches my Node-RED flow from a shared MAVLink connection
  I want heartbeats from one vehicle without the rest of its telemetry.
  When I investigate an unfamiliar device, I also want to see messages
  my dialect cannot decode, without losing the filters I already set.

  Background:
    Given a freshly deployed mavlink-in node wired to a Debug node showing the complete message
    And the connection carries traffic from systems 1 and 2
    And my dialect recognizes HEARTBEAT and ATTITUDE but has no definition for message ID 60000
    And all filters are blank, rate limiting is off, and both checkboxes are off

  Scenario: See the sender and the original heartbeat fields
    Given I select HEARTBEAT in Messages
    When system 2 component 1 sends a HEARTBEAT with these fields
      | type | autopilot | base_mode | custom_mode | system_status | mavlink_version |
      | 2    | 3         | 217       | 4           | 4             | 3               |
    Then Debug shows exactly one message
      | msg.topic | msg.sysid | msg.compid |
      | HEARTBEAT | 2         | 1          |
    And msg.payload contains all six fields with the values shown above

  Scenario Outline: Decide whether to see unknown IDs alongside normal traffic
    Given Messages is <selection>
    And Show unknown ids is <show>
    When system 1 component 1 sends these frames in order
      | frame     |
      | HEARTBEAT |
      | ID 60000  |
      | ATTITUDE  |
      | HEARTBEAT |
    Then Debug shows exactly these topics in order: <topics>

    Examples:
      | selection | show | topics                                        |
      | blank     | off  | HEARTBEAT, ATTITUDE, HEARTBEAT                |
      | blank     | on   | HEARTBEAT, UNKNOWN_60000, ATTITUDE, HEARTBEAT |
      | HEARTBEAT | off  | HEARTBEAT, HEARTBEAT                          |
      | HEARTBEAT | on   | HEARTBEAT, UNKNOWN_60000, HEARTBEAT           |

  Scenario: Inspect an unknown frame from just the sender I selected
    Given I select HEARTBEAT in Messages and turn on Show unknown ids
    And I set Sysid to 1 and Compid to 42
    When these frames arrive in order
      | sysid | compid | message ID | payload bytes in hex |
      | 2     | 42     | 60000      | AA BB                |
      | 1     | 1      | 60000      | CC DD                |
      | 1     | 42     | 60000      | 00 7F FF             |
    Then Debug shows exactly one message
      | msg.topic     | msg.sysid | msg.compid | msg.payload.msgid |
      | UNKNOWN_60000 | 1         | 42         | 60000             |
    And msg.payload.payload is a Buffer containing exactly the three bytes 00 7F FF

  Scenario: One vehicle's rate limit does not silence another
    Given I set Rate limit to "ATTITUDE=2"
    When these ATTITUDE frames arrive in order
      | elapsed ms | sysid | compid | roll |
      | 0          | 1     | 1      | 0.0  |
      | 100        | 1     | 1      | 0.5  |
      | 200        | 2     | 1      | 0.5  |
      | 600        | 1     | 1      | 1.0  |
    Then Debug shows exactly these ATTITUDE messages in order
      | msg.sysid | msg.compid | msg.payload.roll |
      | 1         | 1          | 0.0              |
      | 2         | 1          | 0.5              |
      | 1         | 1          | 1.0              |

  Scenario: Report a change in attitude even if it first occurred between allowed updates
    Given I turn on Changed only and leave Compare fields blank
    And I set Rate limit to "ATTITUDE=2"
    When system 1 component 1 sends these ATTITUDE frames with all other fields unchanged
      | elapsed ms | time_boot_ms | roll |
      | 0          | 10000        | 0.0  |
      | 100        | 10100        | 0.5  |
      | 600        | 10600        | 0.5  |
      | 1200       | 11200        | 0.5  |
    Then Debug shows exactly these ATTITUDE messages in order
      | msg.payload.time_boot_ms | msg.payload.roll |
      | 10000                    | 0.0              |
      | 10600                    | 0.5              |

  Scenario: Editing a message in one flow leaves another flow's data intact
    Given two mavlink-in nodes on the same connection both select HEARTBEAT
    And the first flow sets msg.payload.custom_mode to 99 before its Debug node
    And the second flow sends the message straight to its own Debug node
    When system 1 component 1 sends one HEARTBEAT with custom_mode 4
    Then the first Debug node shows one HEARTBEAT with custom_mode 99
    And the second Debug node shows one HEARTBEAT with custom_mode 4

  Scenario: Listen for requests addressed to this component
    Given I set To sysid to 7 and To compid to 100
    When 250.190 sends these frames in order
      | message            | target_system | target_component |
      | PARAM_REQUEST_LIST | 7             | 100              |
      | PARAM_REQUEST_LIST | 7             | 1                |
      | PARAM_REQUEST_LIST | 8             | 100              |
      | PARAM_REQUEST_LIST | 0             | 0                |
      | HEARTBEAT          | absent        | absent           |
    Then Debug shows only the requests for 7.100 and 0.0 in that order
    And both outputs identify the sender as msg.sysid 250 and msg.compid 190

  Scenario: A field filter can match zero
    Given I set Field to "custom_mode" and its value to "0"
    When 1.1 sends an ATTITUDE followed by HEARTBEATs with custom_mode 3 and 0
    Then Debug shows only the HEARTBEAT with custom_mode 0

  Scenario: Follow roll changes while still receiving the rest of the attitude
    Given I turn on Changed only and set Compare fields to "roll"
    When 1.1 sends these ATTITUDE frames in order
      | roll | pitch |
      | 0    | 0     |
      | 0    | 0.25  |
      | 0.5  | 0.25  |
    Then Debug shows the first and third frames only
    And the last payload includes both roll 0.5 and pitch 0.25
