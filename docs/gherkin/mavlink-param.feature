Feature: mavlink-param reads, writes and collects parameters
  Continue carries a message on Build or Send and parameter data after confirmation.
  Status carries progress and terminal fields at the message root.

  Background:
    Given the vehicle is system 7 component 1

  Scenario Outline: Build a read using one identifier
    Given Read one uses Build with parameter name "RC1_MIN"
    When msg.payload is {"paramIndex":<index>}
    Then Continue carries PARAM_REQUEST_READ with param_index <index> and param_id "<name>"
    And Status reports result "built"
    And no request is sent

    Examples:
      | index | name    |
      | -1    | RC1_MIN |
      | 0     |         |

  Scenario: Send a write without waiting for an echo
    Given Set one uses Send with a configured value of 1100
    When msg.payload is {"paramId":"RC1_MIN","value":1050,"paramType":"MAV_PARAM_TYPE_INT16","paramEncoding":"c-cast"}
    Then the vehicle receives PARAM_SET with param_id "RC1_MIN", param_type 4 and param_value 1050
    And Continue carries that message
    And Status reports result "sent"

  Scenario: Read a bytewise integer by index
    Given Read one uses Send and echo-confirm
    When msg.payload is {"paramIndex":2,"paramEncoding":"bytewise"}
    Then the vehicle receives PARAM_REQUEST_READ for index 2
    When the vehicle returns PARAM_VALUE for index 1
    Then Continue remains silent
    When it returns PARAM_VALUE for index 2 with param_id "SYS_AUTOSTART", param_type 6 and param_value bits 0x00000FA1
    Then Continue carries {"paramId":"SYS_AUTOSTART","paramType":6,"value":4001,"index":2}
    And Status reports result "succeeded" and detail "value-received"

  Scenario: A write completes on a matching parameter echo
    Given Set one uses Send and echo-confirm
    When msg.payload is {"paramId":"RC1_MIN","paramType":"MAV_PARAM_TYPE_INT16","value":1050,"paramEncoding":"c-cast"}
    And the vehicle returns PARAM_VALUE for "RC1_MIN" with param_type 4 and value 1100
    Then Continue remains silent
    When the vehicle echoes "RC1_MIN" with param_type 4 and value 1050
    Then Continue carries {"paramId":"RC1_MIN","paramType":"MAV_PARAM_TYPE_INT16","value":1050}
    And Status reports result "succeeded" and detail "echo-confirmed"

  Scenario: No echo after all write attempts
    Given Set one uses Send and echo-confirm with one retry
    When I write "RC1_MIN" and the target stays silent for two timeout windows
    Then the vehicle has received PARAM_SET twice
    And Status reports result "unconfirmed"
    And Continue emits nothing

  Scenario: Collect an out-of-order list across a retry
    Given Request list uses collect with one retry and c-cast encoding
    When I request the list and the target advertises two parameters
    And the vehicle returns index 1 twice and then falls silent for one timeout window
    Then the node sends a second PARAM_REQUEST_LIST
    And Continue remains silent
    When the vehicle returns index 0
    Then Continue carries exactly two entries in index order 0, 1
    And each entry contains paramId, numeric paramType, value and index
    And Status reports result "succeeded", count 2 and detail "list-complete"

  Scenario: The advertised table is empty
    Given Request list uses collect
    When the first PARAM_VALUE advertises param_count 0
    Then Continue carries []
    And Status reports result "succeeded", count 0 and detail "list-complete"

  Scenario: Report an incomplete collection
    Given Request list uses collect with zero retries
    When the vehicle returns only index 0 of two parameters before the timeout
    Then Status reports result "failed", phase "aborted" and received 1
    And Continue emits nothing

  Scenario: Replace a pending read
    Given Read one is awaiting "RC1_MIN"
    When I request "RC1_MAX" through the same node
    Then Status reports result "cancelled" and detail "superseded" for the first read
    And the new request names "RC1_MAX"

  Scenario: Suppress a write
    Given Set one uses Send
    When msg.payload is false
    Then no parameter is written and neither output fires
