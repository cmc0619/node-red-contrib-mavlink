Feature: Inspect the latest known vehicle state or follow changes
  I can ask for one snapshot or listen for selected events without polling the vehicle.

  Background:
    Given a mavlink-state node on a test link
    And systems 7 and 8 have each sent a HEARTBEAT from component 1

  Scenario: Override a saved filter for just one snapshot
    Given Snapshot mode with Filter sysid 7 and Filter compid 1
    When I inject these payloads in order
      | payload                  |
      | {"sysid":8}              |
      | {"sysid":8,"compid":100} |
      | {}                       |
    Then these are the complete sets of returned peers in order
      | peer and component | Status result | Status count |
      | 8.1                | succeeded     | 1            |
      | none               | succeeded     | 0            |
      | 7.1                | succeeded     | 1            |
    And the empty result is an empty array on Continue

  Scenario: Read position in degrees and metres without inventing a heading
    Given Snapshot mode for 7.1 and no GPS_RAW_INT has arrived
    When 7.1 sends GLOBAL_POSITION_INT with these wire values
      | lat       | lon         | alt     | relative_alt | hdg   |
      | 400000000 | -1050000000 | 1625000 | 12500        | 65535 |
    And I request a snapshot
    Then the returned component has this position
      """
      {"lat":40,"lon":-105,"alt":1625,"relativeAlt":12.5,"heading":null}
      """
    And its gps is null
    When I request a later snapshot without another position update
    Then the position is unchanged and its section age has increased

  Scenario: A flow cannot edit the vehicle's stored telemetry
    Given Snapshot mode for 7.1 and a reported altitude of 130 metres
    When I change the returned position.alt to 999 in a downstream Function node
    And I request a new snapshot without another altitude report
    Then position.alt in the new snapshot is 130

  Scenario: Report only the selected transition
    Given Feed mode with only "armed-changed" selected
    And the last heartbeat from 7.1 was disarmed
    When 7.1 sends heartbeats with base_mode values 0, 128 and 128 in order
    Then Continue emits exactly one record with these payload fields
      | kind       | event         | sysid | compid | from  | to   |
      | transition | armed-changed | 7     | 1      | false | true |
    And Status emits nothing

  Scenario: Receive vehicle text without mixing snapshots into the feed
    Given Feed mode with only "statustext" selected
    When I inject {"sysid":7} as the payload
    Then neither output emits a message
    When 8.1 sends STATUSTEXT with severity 6 and text "Ready"
    Then Continue emits one payload with kind "statustext", sysid 8, compid 1, severity 6 and text "Ready"
    And Status emits nothing
