Feature: mavlink-mission transfers mission, fence and rally plans
  Continue carries a plan on Build and the terminal success record on Send and confirm.
  Status reports progress and the terminal outcome at the message root.

  Background:
    Given the target is system 7 component 1
    And the selected plan is "mission" unless the input selects another plan

  Scenario: Preview an upload without contacting the vehicle
    Given Upload uses Build with a Vehicle Profile
    When I supply msg.payload.items containing one waypoint with frame 3, command 16, x 40.25, y -75.5 and z 30
    Then Continue carries a plan with operation "upload" and missionType 0
    And its messages are MISSION_COUNT with count 1 followed by MISSION_ITEM_INT with seq 0, x 402500000, y -755000000 and z 30
    And Status reports result "built" and messageCount 2
    And no frame is sent

  Scenario: Download in order despite duplicate replies
    Given Download uses Send and confirm
    When I trigger it with msg.payload equal to {}
    Then the vehicle receives MISSION_REQUEST_LIST with mission_type 0
    When the vehicle reports MISSION_COUNT with count 2
    Then it receives MISSION_REQUEST_INT for seq 0
    When it returns MISSION_ITEM_INT for seq 0 in frame 3 with x 402500000 and y -755000000
    Then Status reports result "progress", phase "item" and seq 0
    And the vehicle receives MISSION_REQUEST_INT for seq 1
    When it repeats seq 0 and then returns seq 1
    Then the node sends MISSION_ACK with type 0
    And Status reports result "succeeded", phase "done" and count 2
    And Continue carries the same record with two ordered items, the first at x 40.25 and y -75.5

  Scenario: Download an empty fence
    Given Download uses Send and confirm
    When I supply msg.payload {"missionType":"fence"}
    Then the vehicle receives MISSION_REQUEST_LIST with mission_type 1
    When it returns MISSION_COUNT with mission_type 1 and count 0
    Then the node sends MISSION_ACK with mission_type 1 and type 0 without requesting items
    And Continue carries result "succeeded", missionType "fence", count 0 and items []

  Scenario: The vehicle chooses upload order and format
    Given Upload uses Send and confirm with two configured waypoints
    When I trigger the upload
    Then the vehicle receives MISSION_COUNT with count 2
    When the vehicle sends MISSION_REQUEST_INT for seq 1 twice
    Then the node answers each request with MISSION_ITEM_INT for seq 1
    When the vehicle sends MISSION_REQUEST for seq 0
    Then the node answers with MISSION_ITEM for seq 0 using decimal degrees for global coordinates
    When the vehicle returns MISSION_ACK with type 0
    Then Status reports result "succeeded", phase "done" and count 2
    And Continue carries that record

  Scenario: An explicitly empty upload replaces configured items
    Given Upload uses Send and confirm with two configured waypoints
    When I supply msg.payload {"items":[]}
    Then the vehicle receives MISSION_COUNT with count 0
    When it returns MISSION_ACK with type 0
    Then Continue carries result "succeeded" and count 0

  Scenario: The vehicle rejects an upload
    Given a mission upload is waiting for item requests
    When the vehicle returns MISSION_ACK with type 4
    Then Status reports result "failed", phase "ack" and resultCode 4 with reason "vehicle rejected upload: NO_SPACE"
    And the node sends no MISSION_CLEAR_ALL
    And Continue emits nothing

  Scenario: Clear only the selected rally points
    Given Clear uses Send and confirm
    When I supply msg.payload {"missionType":"rally"}
    Then the vehicle receives MISSION_CLEAR_ALL with mission_type 2
    When it returns MISSION_ACK with mission_type 2 and type 0
    Then Continue carries result "succeeded", operation "clear" and missionType "rally"

  Scenario: Select a mission sequence
    Given Set current uses Send and confirm with configured sequence 1
    When I supply msg.payload {"seq":4}
    Then the vehicle receives MISSION_SET_CURRENT with seq 4
    When it broadcasts MISSION_CURRENT for seq 1
    Then Continue remains silent
    When it broadcasts MISSION_CURRENT for seq 4
    Then Continue carries result "succeeded" and seq 4

  Scenario: A second operation competes for the same plan
    Given a mission upload is active on this connection for the target
    When another node requests a confirmed mission download for that target on the same connection
    Then the second node reports result "failed" and phase "locked" on Status
    And it sends no MISSION_REQUEST_LIST and emits nothing on Continue

  Scenario: A requested item never arrives
    Given Download uses Send and confirm with one retry and a 1500 ms step timeout
    And the vehicle has advertised one item
    When the vehicle stays silent for two full item request windows
    Then the node has sent MISSION_REQUEST_INT for seq 0 twice
    And Status reports result "failed", phase "aborted" and seq 0
    And Continue emits nothing

  Scenario: Hold a clear operation
    Given Clear uses Send and confirm
    When msg.payload is false
    Then no frame is sent and neither output fires
