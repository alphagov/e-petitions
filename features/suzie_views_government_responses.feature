Feature: Suzie views Government responses
  In order to understand the Government's position on a petition
  As Suzie the signer
  I want to see the original and any revised or corrected Government responses

  Scenario: Suzie views a petition with one Government response
    Given a petition "Ban Badger Baiting" exists with Government response
    When I go to the petition page for "Ban Badger Baiting"
    Then the Government response headings should be "Government responded to this petition"
    And the Government response link should go to the response "Response Summary"

  Scenario: Suzie views a petition with a revised Government response
    Given a petition "Ban Badger Baiting" exists with Government response
    And the petition has a revised Government response "The Government has changed its mind"
    When I go to the petition page for "Ban Badger Baiting"
    Then the Government response headings should be "Government’s revised response to this petition, Government’s original response to this petition"
    And the Government response link should go to the response "The Government has changed its mind"

  Scenario: Suzie views a petition with a revised and a corrected Government response
    Given a petition "Ban Badger Baiting" exists with Government response
    And the petition has a revised Government response "The Government has changed its mind"
    And the petition has a corrected Government response "The Government has corrected its response"
    When I go to the petition page for "Ban Badger Baiting"
    Then the Government response headings should be "Government’s corrected response to this petition, Government’s revised response to this petition, Government’s original response to this petition"
    And the Government response link should go to the response "The Government has corrected its response"

  Scenario: Suzie views an archived petition with a revised Government response
    Given an archived petition "Ban Badger Baiting" exists with Government response
    And the petition has a revised Government response "The Government has changed its mind"
    When I go to the archived petition page for "Ban Badger Baiting"
    Then the Government response headings should be "Government’s revised response to this petition, Government’s original response to this petition"
    And the Government response link should go to the response "The Government has changed its mind"
