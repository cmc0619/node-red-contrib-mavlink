Feature: Exchange MAVLink frames on the configured link
  I want the same flow to work over different transports and send replies to
  the correct vehicle when several vehicles share a connection.

  Scenario Outline: Receive a vehicle heartbeat on a fresh link
    Given I configure a Connection for <transport> with <settings>
    And I attach a mavlink-in node selecting HEARTBEAT
    When the test peer <action> and sends a valid HEARTBEAT from 17/1
    Then I see one message with topic "HEARTBEAT", sysid 17 and compid 1

    Examples:
      | transport | settings                                | action                                |
      | UDP       | bind 127.0.0.1 port 14550               | sends to 127.0.0.1 port 14550         |
      | TCP       | remote 127.0.0.1 port 5760              | accepts the connection on port 5760   |
      | TCP       | bind 127.0.0.1 port 5761 and no remote  | connects to port 5761                 |
      | Serial    | installed serial support, COM3 at 57600 | opens the paired serial port at 57600 |

  Scenario: Route a directed request after learning the vehicle's address
    Given a UDP Connection with default remote 192.0.2.10 port 14550
    And no vehicle has been heard yet
    When I send a request to 17/1
    Then the request goes to 192.0.2.10 port 14550 with target 17/1
    When a valid HEARTBEAT from 17/1 arrives from 192.0.2.17 port 14600
    And I repeat the request
    Then the new request goes only to 192.0.2.17 port 14600 with target 17/1

  Scenario Outline: Distinguish a broadcast target from its network destination
    Given a UDP Connection with swarm address <swarm>
    And the only learned vehicles are 17/1 at 192.0.2.17:14550 and 18/1 at 192.0.2.18:14550
    When I send a COMMAND_LONG with target_system <system> and target_component 1
    And I set the routing target to the same system and component
    Then a packet capture shows exactly these destinations for that command: <destinations>
    And every captured command still has target_system <system> and target_component 1

    Examples:
      | swarm             | system | destinations                       |
      | none              | 0      | 192.0.2.17:14550, 192.0.2.18:14550 |
      | 192.0.2.255:14550 | 0      | 192.0.2.255:14550                  |
      | 192.0.2.255:14550 | 17     | 192.0.2.17:14550                   |

  Scenario: Do not learn a vehicle from an undecodable frame
    Given an empty peer list and a mavlink-in node with Show unknown ids enabled
    When the only frame received from 17/1 has message ID 60000 absent from my dialect
    Then mavlink-in emits topic "UNKNOWN_60000"
    And a State snapshot still contains no vehicle 17

  Scenario: Ignore my own echo but keep another component of my aircraft
    Given the only local identity on this link is 17/191
    When valid HEARTBEAT frames arrive from 17/191 and 17/1
    Then mavlink-in shows only the heartbeat from 17/1
    And the State snapshot lists 17/1 without 17/191

  Scenario: Lose contact with a vehicle
    Given Stale is 5000 ms and Expire is 15000 ms
    And a State feed is listening for stale and expired events
    When a valid HEARTBEAT arrives from 17/1 followed by 20 seconds of silence
    Then the feed reports "stale" for 17/1 followed by "expired" for 17/1
    And a new snapshot no longer lists 17/1

  Scenario Outline: Distinguish verified traffic from recovery traffic
    Given the Connection has <key> and Accept invalid signatures is <recovery>
    And mavlink-in listens for HEARTBEAT
    When a fresh CRC-valid HEARTBEAT from 17/1 arrives <signature>
    Then the flow receives <result>

    Examples:
      | key           | recovery | signature                    | result                                 |
      | no key        | off      | unsigned                     | one message with msg.trusted undefined |
      | a signing key | off      | signed with the matching key | one message with msg.trusted true      |
      | a signing key | off      | unsigned                     | no message                             |
      | a signing key | off      | signed with a different key  | no message                             |
      | a signing key | on       | signed with a different key  | one message with msg.trusted false     |
      | a signing key | on       | unsigned                     | no message                             |

  Scenario: Sign outgoing traffic without exporting credentials
    Given I configure a passphrase, Link ID 7 and Sign outbound
    When I deploy and send a request
    Then the peer with the same key verifies its MAVLink 2 signature with Link ID 7
    And the exported flow JSON contains no passphrase or raw key

  Scenario: Flag conflicting identities before deployment
    Given the Vehicle Profile target system is 17
    And my default identity is a companion with component 191
    When I add a custom identity with source 17/191 to that Connection
    Then the editor flags the duplicate source pair
    When I change the custom component to 192
    Then the duplicate conflict clears

  Scenario: Disable the link while keeping the flow configured
    Given I deploy a disabled UDP Connection with a heartbeat identity
    When I send a command through it at the Send tier
    Then the Connection shows "disabled" and emits no heartbeat or command
    And the command reports a failure mentioning "connection disabled"
