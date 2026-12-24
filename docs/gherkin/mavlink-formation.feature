Feature: mavlink-formation assigns a reposition command to each follower
  The heading and pitch rotate the pattern. Each input requests one placement.

  Background:
    Given the Connection has active autopilots 2.1, 4.1 and 8.1
    And Formation lists sysids "8,2,4" with spacing 10 metres
    And the configured heading and pitch are both 0 degrees

  Scenario Outline: Preview a shape around a fixed anchor
    Given Build uses the "<shape>" shape and a fixed anchor at latitude 0, longitude 0, altitude 40
    When msg.payload is {}
    Then Continue emits three COMMAND_INT messages for command 192 in frame 3 in system order 2, 4, 8
    And system 2 gets x 0, y 0 and z 40
    And system 4 gets x <x>, y <y> and z <z>
    And Status reports result "succeeded", count 3 and node "mavlink-formation"
    And no packet is sent

    Examples:
      | shape  | x    | y    | z  |
      | line   | 0    | 898  | 40 |
      | column | -898 | 0    | 40 |
      | wedge  | -898 | 898  | 40 |
      | circle | 898  | 0    | 40 |
      | sphere | 0    | 0    | 50 |
      | grid   | -898 | -449 | 40 |

  Scenario: Follow a leader's heading and altitude
    Given Send uses a column behind leader 4 with the configured heading blank
    And leader 4 reports latitude 0, longitude 0, altitude 150 metres MSL and heading 90 degrees
    When msg.payload is {}
    Then only systems 2 and 8 receive COMMAND_INT in frame 0 with z 150
    And their y coordinates are -898 and -1797 respectively
    And Continue carries the successful aggregate and Status reports leader 4 and count 2

  Scenario: Override a leader with a position and pitch the column
    Given Build uses a column with leader 4
    When msg.payload is {"anchor":{"lat":0,"lon":0,"alt":40},"headingDeg":90,"pitchDeg":30}
    Then Continue includes system 4 as the second of three targets in frame 3
    And its x, y and z are 0, -778 and 35
    And the Status record has no leader field

  Scenario: Promote a missing leader for a single run
    Given Send uses a line behind configured leader 4 with promotion enabled
    And only systems 2 and 8 have reported positions
    When a placement is requested
    Then Status reports leader 8 and only systems 2 and 4 receive commands
    When system 4 reports a position and another placement is requested
    Then Status reports leader 4 and only systems 2 and 8 receive commands

  Scenario: No fix is available for the configured leader
    Given Send uses leader 4 with promotion disabled
    And leader 4 has never reported a position
    When a placement is requested
    Then Status reports "failed", Continue stays silent and no command is sent

  Scenario: A follower declines its position
    Given Send and confirm uses leader 4 with a known position
    When system 2 denies its reposition command and system 8 accepts its command
    Then Status reports "failed" with member results "denied" and "accepted" in that order
    And Continue stays silent
