Feature: Compose a MAVLink message from saved fields and a flow's input
  I can inspect a complete message before deciding where or whether to send it.

  Background:
    Given a mavlink-build node using the common dialect
    And its message is REQUEST_DATA_STREAM with these saved fields
      | target_system | target_component | req_stream_id | req_message_rate | start_stop |
      | 12            | 1                | 6             | 5                | 1          |
    And Repeat is off

  Scenario: Preview one change without a connection
    Given Delivery is Build and no connection is selected
    When I inject this message
      """
      {"topic":"preview","payload":{"req_message_rate":2}}
      """
    Then Continue carries topic "preview" and this payload
      """
      {
        "tier":"build",
        "messageName":"REQUEST_DATA_STREAM",
        "message":{
          "name":"REQUEST_DATA_STREAM",
          "fields":{"target_system":12,"target_component":1,"req_stream_id":6,"req_message_rate":2,"start_stop":1}
        }
      }
      """
    And Status reports result "built" and tier "build"
    And no frame is sent

  Scenario: A zero override lasts for one trigger
    Given Delivery is Build
    When I inject {"start_stop":0} and then {} as consecutive payloads
    Then the two Continue messages have payload.message.fields.start_stop values 0 and 1 in that order

  Scenario: Preserve an integer larger than JavaScript's safe integer range
    Given Delivery is Build and I change Message to SYSTEM_TIME
    When I inject {"time_unix_usec":"9007199254740993","time_boot_ms":8} as the payload
    Then payload.message.fields.time_unix_usec is the exact BigInt 9007199254740993
    And payload.message.fields.time_boot_ms is 8

  Scenario: Send a one-off override and continue with the original trigger
    Given Delivery is Send on a connected test link with default band 2
    When I inject {"topic":"slow","band":4,"payload":{"req_message_rate":1}}
    Then the receiver gets one REQUEST_DATA_STREAM for system 12 component 1 at 1 Hz
    And Continue carries topic "slow", band 4 and payload {"req_message_rate":1}
    And Status reports result "sent", tier "send" and band 4

  Scenario: Repeat uses the saved values without an input
    Given Delivery is Build and Repeat is 1000 ms
    When the node runs for two repeat intervals without an input
    Then Continue emits two previews with req_message_rate 5
    When I remove the node and deploy again
    Then no further previews arrive

  Scenario: Suppress a single trigger
    Given Delivery is Send on a connected test link
    When I inject the boolean false as msg.payload
    Then neither output emits a message and the receiver gets no request
