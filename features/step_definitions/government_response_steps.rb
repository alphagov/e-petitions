When(/^I open "([^"]*)"$/) do |summary|
  find(:css, "summary", text: summary).click
end

Then(/^the Government responses should be "([^"]*)"$/) do |response_types|
  expected = response_types.split(",").map(&:strip)
  actual = all(:css, "table.petition-responses tbody tr td:first-child").map { |cell| cell.text.strip }
  expect(actual).to eq(expected)
end

Then(/^the "([^"]*)" field should have no option selected$/) do |field|
  expect(find_field(field).value).to be_blank
end

Then(/^the latest Government response should show "([^"]*)" petitioners emailed$/) do |status|
  row = first(:css, "table.petition-responses tbody tr")
  expect(row).to have_css("td:nth-child(3)", exact_text: status)
end

Given(/^the petition has an? (revised|corrected) Government response "([^"]*)"$/) do |response_type, summary|
  @petition.government_responses.each_with_index do |response, index|
    response.update_columns(created_at: (index + 1).days.ago)
  end

  factory = @petition.is_a?(Archived::Petition) ? :archived_government_response : :government_response

  FactoryBot.create(factory,
    petition: @petition,
    response_type: response_type,
    summary: summary,
    responded_on: Date.current,
    created_at: Time.current
  )
end

Then(/^the Government response headings should be "([^"]*)"$/) do |headings|
  expected = headings.split(", ")
  actual = all(:css, ".petition-timeline li h3").map { |h3| h3.text.strip }.grep(/Government(’s .* response to| responded to) this petition/)
  expect(actual).to eq(expected)
end

Then(/^the Government response link should go to the response "([^"]*)"$/) do |summary|
  expect(page).to have_css("nav a[href='#response']", text: "Government response")
  expect(page).to have_css("li#response", text: summary, count: 1)
end

Given(/^an archived petition "([^"]*)" exists with Government response$/) do |action|
  @petition = FactoryBot.create(:archived_petition, :response, action: action)
end
