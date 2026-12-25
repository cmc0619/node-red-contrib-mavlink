Feature: mavlink-fanout replicates a built message across autopilots
  Status carries one aggregate at the message root. Each member has its own result.

  Scenario: Preview a list without a Connection
    Given Build uses a sequential list of sysids 7 and 3 without a Connection
    When msg.payload is a built COMMAND_LONG for command 178 addressed to 9.42
    Then Continue emits one COMMAND_LONG for 3.1 followed by one for 7.1
    And Status reports result "succeeded", count 2 and both member results "built"
    And no packet is sent

  Scenario: Raw targets replace configured members and offsets
    Given Build lists system 9 with an upward offset of 5 metres
    When msg.payload.message is a built COMMAND_INT for command 192 in frame 3 with z 20
    And msg.payload.targets is [{"sysid":3,"x":399500000},{"sysid":7,"z":35}]
    Then Continue carries messages for 3.1 with x 399500000 and z 20 and for 7.1 with z 35
    And system 9 is absent from Status.members

  Scenario: Apply a member's metre offset in local NED
    Given Build lists only system 3 with offsets north 4, east 2 and up 5
    When the input is SET_POSITION_TARGET_LOCAL_NED in frame 1 with x 10, y 20 and z -8
    Then Continue carries the message for 3.1 with x 14, y 22 and z -13

  Scenario: An armed filter finds nobody
    Given sequential Send selects armed vehicles and all active peers are disarmed
    When a built speed command arrives
    Then Status reports result "empty", success false, count 0 and members []
    And the node badge is grey, Continue stays silent and nothing is sent

  Scenario: Stop launching members after the first denial
    Given sequential Send and confirm selects active systems 3, 7 and 9
    And concurrency is 1 and Stop on error is enabled
    When system 3 accepts the speed command and system 7 denies it
    Then system 9 receives no command
    And Status reports "failed" with member results "accepted", "denied" and "skipped" in system order
    And Continue stays silent

  Scenario: Overlap two command waits while spacing transmissions
    Given sequential Send and confirm selects active systems 3, 7 and 9
    And concurrency is 2, intervalMs is 100 and timeoutMs is 2000
    When a built speed command arrives and neither of the first two vehicles answers for 300 ms
    Then 3.1 and 7.1 have received the command at least 100 ms apart and 9.1 has received nothing
    When 7.1 accepts and then 9.1 and 3.1 accept their commands
    Then Continue carries the successful aggregate with members ordered 3, 7, 9

  Scenario: A parameter write receives a matching echo
    Given sequential Send and confirm selects only active system 3
    When a PARAM_SET for SYSID_MYGCS with value 42 receives the matching PARAM_VALUE from 3.1
    Then Status reports member 3 as "accepted" with confirmedBy "echo"
    And Continue carries the successful aggregate

  Scenario: Collect individual acknowledgements for a single broadcast
    Given broadcast Send and confirm has peers 3.1 and 7.1 and 2 retries configured
    When a built speed command arrives and only 3.1 accepts before timeout
    Then exactly one COMMAND_LONG has been sent to 0.1
    And Status reports "failed" with member results "accepted" and "unconfirmed"
    And Continue stays silent

  Scenario: Broadcast a parameter change
    Given broadcast Send and confirm has peers 3.1 and 7.1
    When a built PARAM_SET arrives
    Then a single PARAM_SET goes to 0.1
    And Continue carries a successful aggregate with both members marked "sent" without waiting for echoes

  Scenario: A broadcast cannot exclude the target of an active stream
    Given broadcast Send has peers 3.1 and 7.1 and Move is streaming to 7.1 on that Connection
    When a built SET_POSITION_TARGET_LOCAL_NED arrives
    Then no broadcast is sent and Continue stays silent
    And Status reports "refused" with success false and count 0
