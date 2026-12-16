module Archived
  class DeliverThresholdResponseEmailJob < ApplicationJob
    include EmailDelivery

    attr_reader :response

    def perform(args)
      @response = args[:response]
      super
    end

    def create_email
      if signature.creator?
        mailer.notify_creator_of_threshold_response petition, signature, response
      else
        mailer.notify_signer_of_threshold_response petition, signature, response
      end
    end
  end
end
