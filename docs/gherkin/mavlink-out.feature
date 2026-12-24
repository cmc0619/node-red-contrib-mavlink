Feature: Send a prepared message and observe acceptance
  I can wire a builder or a telemetry flow into Out without reshaping its fields.
  A sent status tells me the connection accepted the message. It makes no claim
  about whether a remote system received it or acted on it.

  Background:
    Given mavlink-out uses a test connection with one listening receiver
    And the default band is 2 and the sending identity is system 250 component 190

  Scenario Outline: Three input shapes produce the same frame
    When I inject this complete Node-RED message
      """
      <input>
      """
    Then the receiver gets exactly one PARAM_REQUEST_LIST from system 250 component 190
    And its target_system is 7 and target_component is 1
    And Continue passes the original message through once
    And Status reports result "sent", message "PARAM_REQUEST_LIST" and band 2

    Examples:
      | input                                                                                                                                    |
      | {"payload":{"name":"PARAM_REQUEST_LIST","fields":{"target_system":7,"target_component":1}}}                                              |
      | {"topic":"PARAM_REQUEST_LIST","payload":{"target_system":7,"target_component":1}}                                                        |
      | {"topic":"preview","payload":{"tier":"build","message":{"name":"PARAM_REQUEST_LIST","fields":{"target_system":7,"target_component":1}}}} |

  Scenario: Route a request without rewriting its destination fields
    Given the connection has learned distinct UDP endpoints for 7.1 and 8.1
    When I inject this message
      """
      {"target":{"sysid":7,"compid":1},"band":4,"topic":"PARAM_REQUEST_LIST","payload":{"target_system":8,"target_component":1}}
      """
    Then only the endpoint for 7.1 receives the request
    And the decoded request still has target_system 8 and target_component 1
    And Status reports band 4

  Scenario: Send as a second local identity
    Given another bound identity named "camera" has sysid 250 and compid 100
    When I send a PARAM_REQUEST_LIST with msg.identityId set to the node ID of "camera"
    Then the receiver sees sender 250.100
    When I send the same fields without msg.identityId
    Then the receiver sees sender 250.190

  Scenario: Distinguish a full queue from success
    Given the control queue is full and the transport is still blocked
    When I send a PARAM_REQUEST_LIST for 7.1 on band 2
    Then Status reports result "failed" with the queue overflow in detail
    And Continue emits nothing
    And the receiver never gets that request

  Scenario: A suppressed trigger is silent
    When I inject the boolean false as msg.payload
    Then neither output emits a message and the receiver gets no frame
