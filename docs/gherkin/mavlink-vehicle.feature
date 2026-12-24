Feature: Describe the target vehicle independently of the local station
  I want action nodes to agree on the target, dialect and firmware of an aircraft
  and to keep working offline with the dialect I selected.

  Scenario: Use a common target unless I address another vehicle
    Given an ArduPilot Copter profile targeting system 17 component 1
    And a Connection using this profile and GCS identity 255/190
    And a Command node set to send COMMAND_LONG with blank target fields
    When I send a request with no target override
    Then a receiver sees source 255/190 and target 17/1
    When I repeat the request with msg.payload.target set to {"sysid":23,"compid":1}
    Then a receiver sees source 255/190 and target 23/1
    And the saved Vehicle Profile still targets 17/1

  Scenario: Start without network access
    Given a fresh installation with no downloaded dialects and no Internet access
    When I select ardupilotmega and its Seed version and deploy
    Then I can decode a HEARTBEAT and an ArduPilot AHRS2 message on that Connection
    And a new profile with that primary dialect does not offer common as an extra component

  Scenario: Include a component dialect from its own revision
    Given a profile using common from Seed
    And the dialect library also contains a downloaded ardupilotmega revision
    When I add that ardupilotmega revision under Components and redeploy
    Then mavlink-in recognizes AHRS2 by name alongside HEARTBEAT
    And reopening the profile shows the primary Seed and the selected component revision

  Scenario: Recover a profile moved to a runtime missing its selected snapshot
    Given an imported profile names a downloaded ardupilotmega snapshot absent on this runtime
    When I deploy it
    Then the profile shows a red error and cannot supply that snapshot
    When I explicitly select the ardupilotmega Seed and redeploy
    Then the profile returns to idle and HEARTBEAT can be decoded again

  Scenario: Pick the suggested dialect when changing firmware
    Given both development and ardupilotmega are available in the library
    When I change Firmware from ArduPilot to PX4
    Then the editor selects development
    When I switch Firmware back to ArduPilot
    Then the editor selects ardupilotmega

  Scenario: Avoid applying one family's parameter limits to a different aircraft
    Given I use the bundled ArduPilot parameter definitions without local overrides
    When I select Blimp and inspect WP_RADIUS in the Param editor
    Then the documented limits are 0.1 to 10
    When I select Unknown / custom instead and reopen the Param editor
    Then WP_RADIUS and ACRO_BAL_PITCH are both available by name
    And WP_RADIUS has no family-specific limits or choice list

  Scenario: Refresh locally stored parameter descriptions
    Given a saved ArduPilot Copter profile with a parameter definitions URL
    When I click Update and the server returns two distinct valid parameter definitions
    Then the editor reports "Updated 2 parameter definitions."
    When I repeat the update while the server returns HTTP 503
    Then the editor reports "Update failed" and the earlier definitions remain available

  Scenario: Rebuild the compiled dialects after a seed update
    Given one previously compiled dialect is cached
    When I click Rebuild dialect and the operation succeeds
    Then the editor reports that one cached dialect was dropped and requests a redeploy
    When I redeploy the profile with the new Seed selected
    Then the updated message definitions are available on its Connection
