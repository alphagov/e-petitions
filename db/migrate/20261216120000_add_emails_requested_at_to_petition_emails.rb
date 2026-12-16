class AddEmailsRequestedAtToPetitionEmails < ActiveRecord::Migration[8.0]
  def change
    add_column :petition_emails, :emails_requested_at, :datetime
  end
end
