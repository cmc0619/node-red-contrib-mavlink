Feature: Choose who Node-RED is on the MAVLink link
  I want a receiver to distinguish the ground station from each onboard computer
  even when one Node-RED installation speaks for all of them.

  Background:
    Given a Vehicle Profile with target system 17 and target component 1
    And a monitor receiving outbound frames from its Connection

  Scenario: Announce a ground station with the editor defaults
    Given I bind a new GCS identity with its suggested settings
    When I deploy and observe successive heartbeats on an idle link
    Then the monitor receives a HEARTBEAT about once per second from 255/190
    And the decoded fields include
      | type | autopilot | base_mode | custom_mode | system_status |
      | 6    | 8         | 0         | 0           | 4             |

  Scenario: Two onboard computers share a system but have distinct components
    Given I bind two companion identities with component IDs 191 and 192
    When I deploy the Connection
    Then the monitor sees these two HEARTBEAT sources
      | system | component | type | autopilot |
      | 17     | 191       | 18   | 8         |
      | 17     | 192       | 18   | 8         |

  Scenario: Only the companion follows a change of vehicle
    Given I bind a GCS at 254/190 and a companion with component ID 193
    When I change the Vehicle Profile target system from 17 to 23 and redeploy
    Then the GCS heartbeats still come from 254/190
    And the companion heartbeats now come from 23/193
    And the previous companion at 17/193 no longer sends heartbeats

  Scenario: A custom identity keeps its chosen source and heartbeat
    Given I bind a Custom identity at 42/100 with heartbeat type MAV_TYPE_CAMERA
    And I set HB Autopilot to MAV_AUTOPILOT_INVALID and HB Interval to 2000 ms
    When I deploy and observe successive heartbeats on an idle link
    Then the monitor receives a HEARTBEAT about every two seconds from 42/100
    And its type is 30 and its autopilot is 8

  Scenario: Choose a source independently of the command destination
    Given I bind the GCS at 255/190 as default and the companion at 17/191 as extra
    When I send one request for autopilot capabilities to 17/1 from each identity
    Then the monitor sees two COMMAND_LONG frames with command 520
      | source  | target_system | target_component |
      | 255/190 | 17            | 1                |
      | 17/191  | 17            | 1                |
