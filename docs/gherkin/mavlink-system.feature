Feature: mavlink-system transfers onboard logs, files and vehicle configuration
  Continue preserves input metadata and replaces msg.payload with the product.
  Status carries progress and terminal results at the message root.

  Background:
    Given System targets the autopilot at 7.1 on the selected Connection

  Scenario: List logs arriving out of order
    Given Logs is set to List
    When a request with msg.topic "survey" receives LOG_ENTRY for IDs 5 then 4 out of two logs
    Then Continue keeps msg.topic "survey" and carries both entries ordered 4, 5
    And each entry has id, numLogs, lastLogNum, timeUtc and size
    And Status reports "progress" for each entry then "succeeded" with count 2 and no entries array

  Scenario: Recover only a gap in a known-length log
    Given Logs is set to Download with configured log ID 4 and one retry
    When msg.payload is {"id":5,"size":270}
    And LOG_DATA for log 5 supplies 90 bytes at offset 0 and 90 bytes at offset 180
    And the timeout elapses without another packet
    Then the next LOG_REQUEST_DATA asks for offset 90 and count 90
    When those 90 bytes arrive
    Then Continue carries msg.logId 5 and a 270-byte Buffer in offset order without waiting for EOF
    And Status reports "succeeded" with size 270 and no data field

  Scenario: Download a log of unknown length
    Given Logs is set to Download with no exact size supplied
    When log 5 returns 90 bytes at offset 0 followed by 12 bytes at offset 90
    Then Continue carries a 102-byte Buffer and msg.logId 5
    And the node sends LOG_REQUEST_END

  Scenario: A stalled log transfer exhausts its retry budget
    Given Logs is set to Download with one retry
    When log 5 receives no response through both timeout windows
    Then the node sends LOG_REQUEST_END and Status reports "failed"
    And Continue stays silent

  Scenario: List a remote directory
    Given Files is set to List
    When msg.payload.path is "/cfg" and the directory contains only a three-byte file "a.txt"
    Then Continue carries [{"name":"a.txt","type":"file","size":3}]
    And Status reports "succeeded" with count 1

  Scenario: Download a file using a path override
    Given Files is set to Download with configured path "/default.txt"
    When msg.payload.path is "/cfg/a.txt" and the peer returns the bytes 61 62 63 in hexadecimal
    Then Continue carries a Buffer containing "abc"
    And Status reports "succeeded" without the file contents

  Scenario: Upload the payload Buffer to a path on the message
    Given Files is set to Upload
    When msg.path is "/cfg/a.txt" and msg.payload is a Buffer containing "abc"
    And the peer acknowledges the file transfer and session cleanup
    Then Continue carries {"bytes":3}
    And Status reports "succeeded" for service "files" and operation "upload"

  Scenario: A second file operation targets a busy peer
    Given another file transfer is active on the same Connection to 7.1
    When a Files list request arrives
    Then Status reports result "failed" with phase "locked"
    And Continue stays silent

  Scenario: Capture a full backup
    Given Backup is selected and "/cfg" contains only the file "a.txt" containing "abc"
    When the parameter, fence, rally and file transfers all succeed
    Then Continue carries a bundle with exactly the sections parameters, fence, rally and files
    And its files section is {"root":"/cfg","directories":[],"files":[{"path":"a.txt","data":"YWJj"}]}
    And Status reports "succeeded" without a copy of the bundle

  Scenario: Keep the available sections after a fence failure
    Given Backup is selected
    When parameters succeed, the fence times out and the rally and file transfers succeed
    Then Continue carries only parameters, rally and files
    And Status reports "partial" with a phase and reason under failed.fence

  Scenario: Restore just the files under a new root
    Given Restore selects only files and msg.path is "/copy"
    When the input bundle contains files rooted at "/cfg" with no subdirectories and one file "a.txt" encoded as "YWJj"
    And the vehicle accepts the restore
    Then the only uploaded file is "/copy/a.txt" containing "abc"
    And the Continue payload as JSON is {"result":"succeeded","sections":{"files":{"files":1,"directories":0,"bytes":3}}}

  Scenario: Preserve earlier writes on a partial restore
    Given Restore selects fence and rally
    When the vehicle accepts two fence items and rejects the rally transfer
    Then Continue reports result "partial", sections.fence 2 and a reason under failed.rally
    And Status reports "partial" and the fence is left in place

  Scenario: No selected section succeeds
    Given Restore selects only parameters
    When the parameters transfer fails
    Then Status reports "failed" with a reason under failed.parameters
    And Continue stays silent
