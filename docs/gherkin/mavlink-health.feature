Feature: Keep a companion visible only while its flow reports healthy
  I want a lost health signal to stop that component's heartbeat while other
  identities on the same link continue to announce themselves.

  Background:
    Given a Connection with healthy identities "station" at 255/190 and "camera" at 17/191
    And both identities send heartbeats once per second
    And a Health node for identity ID "camera" with Default lease set to 5 seconds
    And I observe both Continue and Status as complete messages

  Scenario: Let a lease expire without another input
    When I send this message to Health
      """
      {"topic":"watchdog","payload":{"health":"ok"}}
      """
    Then Continue emits that message unchanged once
    And Status emits a record with these top-level fields
      | node           | identity | result  | ttlS |
      | mavlink-health | camera   | healthy | 5    |
    When five seconds pass without renewal
    Then Status emits one record with result "lease-expired" and identity "camera"
    And Continue emits nothing further
    And subsequent heartbeat intervals carry 255/190 but no 17/191

  Scenario: Another flow renews the same lease with a shorter duration
    Given a second Health node for "camera" on the same Connection
    When I send these payloads at the indicated times
      | elapsed seconds | Health node | payload                   |
      | 0               | first       | {"health":"ok"}           |
      | 4               | second      | {"health":"ok","ttl_s":3} |
    Then the second node reports result "healthy" with ttlS 3
    And neither node reports expiry at second 5
    And both nodes report "lease-expired" at second 7 if no more messages arrive

  Scenario: A fatal assertion cancels the deadline and recovery resumes heartbeats
    Given the camera has four seconds left on its lease
    When I send payload {"health":"fatal"}
    Then Continue emits the original message and Status reports "faulted" for "camera"
    And the next three heartbeat intervals carry no 17/191 heartbeat
    And the old deadline passes without a "lease-expired" record
    When I send payload {"health":"ok"}
    Then Status reports "healthy" and the next scheduled 17/191 heartbeat is visible again

  Scenario: Suppressing an input does not renew a lease
    Given the camera has two seconds left on its lease
    When I send the boolean false as msg.payload
    Then neither output emits a message on that input
    And Status still reports "lease-expired" two seconds later

  Scenario: A disabled link cannot accept a health assertion
    Given I disable the Connection and redeploy
    When I send payload {"health":"ok"}
    Then Continue emits nothing
    And Status reports result "failed" with detail containing "connection disabled"
    And no heartbeat appears on the disabled link
