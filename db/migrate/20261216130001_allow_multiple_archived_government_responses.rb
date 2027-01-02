class AllowMultipleArchivedGovernmentResponses < ActiveRecord::Migration[8.0]
  def change
    add_column :archived_government_responses, :response_type, :string, limit: 20
    remove_index :archived_government_responses, :petition_id, unique: true
    add_index :archived_government_responses, [:petition_id, :created_at], name: "index_archived_government_responses_on_petition_id_created_at"
  end
end
