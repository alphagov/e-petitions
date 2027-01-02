class AddEmailTrackingToArchivedGovernmentResponses < ActiveRecord::Migration[8.0]
  def change
    add_column :archived_government_responses, :email_count, :integer
    add_column :archived_government_responses, :emails_requested_at, :datetime
    add_column :archived_government_responses, :emails_enqueued_at, :datetime
  end
end
