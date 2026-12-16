module Archived
  class EmailThresholdResponseJob < ApplicationJob
    include EmailAllPetitionSignatories

    self.email_delivery_job_class = Archived::DeliverThresholdResponseEmailJob
    self.timestamp_name = 'government_response'

    after_enqueue_send_email_jobs do
      petition.government_response&.update_columns(
        email_count: petition.signatures.subscribers,
        emails_enqueued_at: Time.current
      )
    end
  end
end
