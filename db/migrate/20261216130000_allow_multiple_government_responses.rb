class AllowMultipleGovernmentResponses < ActiveRecord::Migration[8.0]
  def change
    add_column :government_responses, :response_type, :string, limit: 20
    remove_index :government_responses, :petition_id, unique: true
    add_index :government_responses, [:petition_id, :created_at]
  end
end
