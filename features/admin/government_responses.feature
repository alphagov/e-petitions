@admin
Feature: Moderator manages Government responses
  In order to keep petitioners informed about the Government's position
  As a moderator
  I want to add, revise, correct and remove Government responses

  Scenario: Adding the original Government response
    Given a petition "Ban Badger Baiting" exists awaiting Government response
    And I am logged in as a moderator
    When I go to the admin government response page for "Ban Badger Baiting"
    Then the markup should be valid
    And I should not see "Add a new response"
    And I should not see "Response type"
    When I fill in "Summary quote" with "The Government agrees"
    And I fill in "Response in full" with "We will ban badger baiting"
    And I press "Publish response"
    Then I should see "Created Government response successfully"
    When I go to the admin government response page for "Ban Badger Baiting"
    Then the Government responses should be "Original"
    And the latest Government response should show "Not sent" petitioners emailed

  Scenario: Emailing petitioners about a Government response
    Given a petition "Ban Badger Baiting" exists awaiting Government response
    And I am logged in as a moderator
    When I go to the admin government response page for "Ban Badger Baiting"
    And I fill in "Summary quote" with "The Government agrees"
    And I press "Email and publish response"
    Then I should see "Email will be sent overnight"
    When I go to the admin government response page for "Ban Badger Baiting"
    Then the latest Government response should show "1" petitioners emailed

  Scenario: Adding a revised Government response
    Given a petition "Ban Badger Baiting" exists with Government response
    And I am logged in as a moderator
    When I go to the admin government response page for "Ban Badger Baiting"
    Then the markup should be valid
    And the Government responses should be "Original"
    When I open "Add a new response"
    Then the "Response type" field should have no option selected
    When I select "Revised" from "Response type"
    And I fill in "Summary quote" with "The Government has changed its mind"
    And I press "Publish response"
    Then I should see "Created Government response successfully"
    When I go to the admin government response page for "Ban Badger Baiting"
    Then the Government responses should be "Revised, Original"
    When I go to the petition page for "Ban Badger Baiting"
    Then I should see "The Government has changed its mind"

  Scenario: A response type is required for a new Government response
    Given a petition "Ban Badger Baiting" exists with Government response
    And I am logged in as a moderator
    When I go to the admin government response page for "Ban Badger Baiting"
    And I open "Add a new response"
    And I fill in "Summary quote" with "The Government has changed its mind"
    And I press "Publish response"
    Then I should see "Response type must be selected"
    And the Government responses should be "Original"

  Scenario: Editing a Government response
    Given a petition "Ban Badger Baiting" exists with Government response
    And I am logged in as a moderator
    When I go to the admin government response page for "Ban Badger Baiting"
    And I follow "Edit"
    Then I should see "Edit government response"
    And the markup should be valid
    And I should not see "Response type"
    When I fill in "Summary quote" with "The Government still agrees"
    And I press "Publish response"
    Then I should see "Updated Government response successfully"
    When I go to the petition page for "Ban Badger Baiting"
    Then I should see "The Government still agrees"

  Scenario: Deleting a Government response
    Given a petition "Ban Badger Baiting" exists with Government response
    And I am logged in as a moderator
    When I go to the admin government response page for "Ban Badger Baiting"
    And I press "Delete"
    Then I should be on the admin government response page for "Ban Badger Baiting"
    And I should see "Deleted Government response successfully"
    And I should not see "Add a new response"
