Feature: The chat app answers, signs in, and keeps a message
  As the owner of the chat site
  I want signing in, a room and a message to work
  So that a build that came out broken is caught before anything else is tested

  # Placed by the workspace's testing setup as a starting point: it is yours to change.
  # The accounts alice and bob are made by the builder (--add-users) and listed in the users registry of cucumber.js.

  @critical
  Scenario: An account signs in
    Given I am logged in as "alice"
    Then I should be logged in as "alice"

  Scenario: A room takes a message and is left again
    Given I am logged in as "bob"
    When I create the room "Site check"
    And I send the message "The site answers"
    Then the timeline should show the message "The site answers"
    When I leave the room "Site check"
    Then the room list should not show the room "Site check"
