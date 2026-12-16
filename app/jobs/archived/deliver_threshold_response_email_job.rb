module Archived
  class DeliverThresholdResponseEmailJob < ApplicationJob
    include EmailDelivery

    attr_reader :response
    delegate :response_type?, to: :response

    def perform(args)
      @response = args[:response]
      super
    end

    def create_email
      response_type? ? updated_response_email : response_email
    end

    private

    def response_email
      if signature.creator?
        mailer.notify_creator_of_threshold_response(petition, signature, response)
      else
        mailer.notify_signer_of_threshold_response(petition, signature, response)
      end
    end

    def updated_response_email
      if signature.creator?
        mailer.notify_creator_of_updated_threshold_response(petition, signature, response)
      else
        mailer.notify_signer_of_updated_threshold_response(petition, signature, response)
      end
    end
  end
end
