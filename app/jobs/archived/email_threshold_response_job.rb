module Archived
  class EmailThresholdResponseJob < ApplicationJob
    include EmailAllPetitionSignatories

    self.email_delivery_job_class = Archived::DeliverThresholdResponseEmailJob
    self.timestamp_name = 'government_response'

    attr_reader :response

    # It's likely that the response got deleted so we just log the error and move on
    rescue_from ActiveJob::DeserializationError do |exception|
      log_exception(exception)
    end

    after_enqueue_send_email_jobs do
      response.update_columns(
        email_count: petition.signatures.subscribers,
        emails_enqueued_at: Time.current
      )
    end

    def perform(args)
      @response = args[:response]
      super
    end

    private

    def mailer_arguments(signature)
      super.merge(response: response)
    end

    def log_exception(exception)
      logger.info(log_message(exception))
    end

    def log_message(exception)
      "#{exception.class.name} while running #{self.class.name}"
    end
  end
end
