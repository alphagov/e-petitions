class BackfillArchivedGovernmentResponsesRespondedOn < ActiveRecord::Migration[8.0]
  # The responded_on column was added in 2018 without backfilling existing
  # responses. They will all have been archived since then, so use the same
  # fallback as Archived::GovernmentResponse#responded_on to make sure that
  # ordering by responded_on works in SQL.
  def up
    execute <<~SQL
      UPDATE archived_government_responses AS r
      SET responded_on = (COALESCE(p.government_response_at, r.created_at) AT TIME ZONE 'UTC' AT TIME ZONE 'Europe/London')::date
      FROM archived_petitions AS p
      WHERE p.id = r.petition_id
      AND r.responded_on IS NULL
    SQL
  end

  def down
    # Nothing to do - the backfilled dates match what the model returned
  end
end
