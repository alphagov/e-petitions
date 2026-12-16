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
