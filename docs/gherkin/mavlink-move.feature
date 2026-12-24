Feature: mavlink-move turns a movement request into a command or setpoint
  Continue carries a built or sent message in msg.payload, or a result for a confirmed command or stream.
  Status carries the outcome at the message root.

  Background:
    Given Move targets system 7 component 1

  Scenario Outline: Preview a Go to command without transmitting
    Given Go to uses Build with altitude reference "<reference>" and Change mode enabled
    And ground speed, radius and yaw are blank
    When msg.payload.position is {"lat":39.95,"lon":-75.16,"alt":60}
    Then Continue carries COMMAND_INT with command 192, frame <frame>, x 399500000, y -751600000 and z 60
    And param1 through param4 are -1, 1, 0 and NaN
    And Status reports "built" and no packet is sent

    Examples:
      | reference | frame |
      | home      | 3     |
      | msl       | 0     |
      | terrain   | 10    |

  Scenario: Send a ground speed change without waiting for an acknowledgement
    Given Speed uses Send with ground speed selected and throttle blank
    When msg.payload.speed is 8
    Then one COMMAND_LONG goes to 7.1 with command 178 and param1 through param3 equal to 1, 8 and -1
    And Continue carries that message and Status reports "sent"

  Scenario Outline: Wait for a terminal answer to a Go to command
    Given Go to uses Send and confirm
    When system 7 component 1 answers the reposition command with IN_PROGRESS and then <answer>
    Then Status reports result "<result>" and resultCode <code>
    And Continue <effect>

    Examples:
      | answer   | result   | code | effect                             |
      | ACCEPTED | accepted | 0    | carries the accepted result record |
      | DENIED   | denied   | 2    | stays silent                       |

  Scenario: A lost acknowledgement cannot repeat a relative turn
    Given Turn uses Send and confirm with 3 retries
    When msg.payload is {"heading":30,"relative":true,"direction":1} and no acknowledgement arrives
    Then just one COMMAND_LONG is sent with command 115, param1 30, param3 1 and param4 1
    And Status reports "unconfirmed" and Continue stays silent

  Scenario Outline: Steer with velocity only
    Given Steer uses Send with reference "<reference>" and a <firmware> profile
    And position, acceleration, yaw and yaw rate are blank
    When msg.payload is {"velocity":{"north":3,"east":1,"up":2},"timeBootMs":800}
    Then Continue carries SET_POSITION_TARGET_LOCAL_NED with coordinate_frame <frame> and time_boot_ms 800
    And vx, vy and vz are 3, 1 and -2 with type_mask 3527
    And Status reports "sent"

    Examples:
      | reference | firmware  | frame |
      | world     | ardupilot | 1     |
      | body      | ardupilot | 9     |
      | body      | px4       | 8     |

  Scenario: Request a one-time climb from the current position
    Given Steer uses Build with Offset from here and all rates blank
    When msg.payload.position is {"north":0,"east":0,"up":10}
    Then Continue carries SET_POSITION_TARGET_LOCAL_NED with coordinate_frame 7 and x, y, z equal to 0, 0, -10

  Scenario: Build a level attitude with thrust
    Given Attitude uses Build with all angular rates blank
    When msg.payload is {"roll":0,"pitch":0,"yaw":0,"thrust":0.6}
    Then Continue carries SET_ATTITUDE_TARGET with q [1,0,0,0], thrust 0.6 and type_mask 7

  Scenario: Scale manual axes and preserve the button mask
    Given Manual uses Build
    When msg.payload is {"stickX":0.5,"stickY":-0.2,"stickZ":0.7,"stickR":0,"buttons":5}
    Then Continue carries MANUAL_CONTROL with target 7, x 500, y -200, z 700, r 0 and buttons 5

  Scenario: Stream a global target and stop it explicitly
    Given Go to uses Stream above home at 5 Hz with a 3000 ms lifetime
    When msg.payload.position is {"lat":39.95,"lon":-75.16,"alt":60}
    Then SET_POSITION_TARGET_GLOBAL_INT repeats with coordinate_frame 6
    And Continue and Status each report "streaming" once
    When msg.payload is {"action":"stop"} before expiry
    Then one final SET_POSITION_TARGET_LOCAL_NED requests zero velocity
    And transmissions stop and both outputs report "stopped"

  Scenario: A steering stream reaches its lifetime
    Given Steer is streaming a nonzero world velocity at 10 Hz with ttlMs 1000
    When the lifetime ends without a replacement
    Then a final SET_POSITION_TARGET_LOCAL_NED commands zero velocity on all axes
    And Status reports "expired" with the sent count and Continue does not fire again

  Scenario: Suppression leaves an existing stream alone
    Given a manual stream is active
    When msg.payload is false
    Then neither output fires for this input and the stream continues
