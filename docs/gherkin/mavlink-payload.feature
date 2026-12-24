Feature: mavlink-payload controls cameras, gimbals and other devices
  Continue carries the built or sent message in msg.payload, or the accepted record after command confirmation.
  Status carries outcome fields at the message root.

  Background:
    Given the selected vehicle is system 7

  Scenario Outline: Preview a device command
    Given the node uses Build with COMMAND_INT and target component 1
    When msg.payload is {"topic":"<topic>","verb":"<verb>","values":<values>}
    Then Continue carries COMMAND_INT with command <id> and the following leading parameters in order <params>
    And Status reports result "built" and confirmation "command_ack"
    And no frame is sent

    Examples:
      | topic     | verb    | values                                        | id    | params  |
      | servo     | set     | {"servo":9,"pwm":1450}                        | 183   | 9,1450  |
      | relay     | repeat  | {"instance":1,"count":3,"period":2}           | 182   | 1,3,2   |
      | gripper   | operate | {"instance":1,"action":1}                     | 211   | 1,1     |
      | winch     | operate | {"instance":1,"action":1,"length":2,"rate":1} | 42600 | 1,1,2,1 |
      | parachute | operate | {"action":1}                                  | 208   | 1       |

  Scenario: Sequence single pictures separately for each camera
    Given Camera photo uses Send with cameraId 0, interval 0 and count 1
    And this runtime has issued no photos for components 100 and 101
    When I take two pictures targeting component 100 and one targeting component 101
    Then the three commands have command 2000 and param4 values 1, 2 and 1 respectively
    And Continue carries each sent message and Status reports "sent" each time

  Scenario: Start and stop continuous capture
    Given Camera photo uses Send targeting component 100
    When msg.payload is {"values":{"cameraId":0,"interval":2,"count":0}}
    Then command 2000 carries param2 2, param3 0 and param4 0
    When msg.payload is {"verb":"stop-photo","values":{"cameraId":0}}
    Then command 2001 carries param1 0

  Scenario: A companion targets a camera rather than its autopilot
    Given Send uses a companion identity on system 7 with configured target component 100
    When I trigger Camera stop photo
    Then the command targets system 7 component 100

  Scenario: Aim by rate with a message
    Given Gimbal aim uses Send and confirm targeting component 154
    And saved values include pitch and yaw angles
    When msg.payload is {"path":"manager","values":{"flags":0,"gimbalDeviceId":1,"pitchRate":0.1,"yawRate":-0.2}}
    Then the device receives GIMBAL_MANAGER_SET_PITCHYAW with pitch_rate 0.1 and yaw_rate -0.2 radians per second
    And pitch and yaw are NaN
    And Continue carries that message immediately
    And Status reports result "sent" and confirmation "none"

  Scenario: Aim by angle with a command
    Given Gimbal aim uses Send and confirm targeting component 154
    When msg.payload is {"path":"manager-cmd","values":{"flags":0,"gimbalDeviceId":1,"pitch":-15,"yaw":30}}
    Then the device receives command 1000 with param1 -15 and param2 30 in degrees and both rates NaN
    And Continue remains silent
    When the target acknowledges command 1000 with ACCEPTED
    Then Status reports result "accepted" and confirmation "command_ack"
    And Continue carries that record

  Scenario: Preview a level attitude
    Given Gimbal aim uses Build for component 154
    When msg.payload is {"path":"attitude","values":{"flags":0,"gimbalDeviceId":1,"roll":0,"pitch":0,"yaw":0}}
    Then Continue carries GIMBAL_MANAGER_SET_ATTITUDE with q equal to [1,0,0,0]
    And Status reports result "built" and confirmation "none"

  Scenario: Override the carrier and coordinate frame for a point of interest
    Given Gimbal ROI set uses Build with COMMAND_LONG
    When msg.payload is {"sendAs":"int","mavFrame":3,"values":{"lat":40.25,"lon":-75.5,"alt":30}}
    Then Continue carries COMMAND_INT with command 195, frame 3, x 402500000, y -755000000 and z 30

  Scenario Outline: Stop the chain on a rejected or unanswered command
    Given Servo set uses Send and confirm with zero retries
    When I issue command 183 and <event>
    Then Status reports result "<result>" and confirmation "command_ack"
    And Continue emits nothing

    Examples:
      | event                                       | result      |
      | the target returns a DENIED acknowledgement | denied      |
      | the acknowledgement window expires silently | unconfirmed |

  Scenario: Suppress a payload action
    Given Camera photo uses Send
    When msg.payload is false
    Then no command is sent and neither output fires
