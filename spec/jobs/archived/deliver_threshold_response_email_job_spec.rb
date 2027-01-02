require 'rails_helper'
require_relative '../shared_examples'

RSpec.describe Archived::DeliverThresholdResponseEmailJob, type: :job do
  let(:requested_at) { Time.current.change(usec: 0) }
  let(:requested_at_as_string) { requested_at.getutc.iso8601(6) }

  let(:petition) { FactoryBot.create(:archived_petition, :response) }
  let(:signature) { FactoryBot.create(:archived_signature, petition: petition) }
  let(:response) { petition.government_response }
  let(:timestamp_name) { 'government_response' }

  let :arguments do
    {
      signature: signature,
      timestamp_name: timestamp_name,
      petition: petition,
      requested_at: requested_at_as_string,
      response: response
    }
  end

  before do
    petition.set_email_requested_at_for(timestamp_name, to: requested_at)
  end

  it_behaves_like "a job to send an signatory email"

  context "when the signature is the creator" do
    before do
      allow(signature).to receive(:creator?).and_return(true)
    end

    it "uses the correct mailer method to generate the email" do
      expect(subject).to receive_message_chain(:mailer, :notify_creator_of_threshold_response).with(petition, signature, response).and_return double.as_null_object
      subject.perform(**arguments)
    end
  end

  context "when the signature is not the creator" do
    before do
      allow(signature).to receive(:creator?).and_return(false)
    end

    it "uses the correct mailer method to generate the email" do
      expect(subject).to receive_message_chain(:mailer, :notify_signer_of_threshold_response).with(petition, signature, response).and_return double.as_null_object
      subject.perform(**arguments)
    end
  end
  %w[revised corrected].each do |response_type|
    context "when the response is #{response_type}" do
      let(:response) do
        FactoryBot.create(:archived_government_response,
          petition: petition,
          response_type: response_type,
          responded_on: petition.government_response.responded_on + 1
        )
      end

      context "and the signature is the creator" do
        before do
          allow(signature).to receive(:creator?).and_return(true)
        end

        it "uses the updated response mailer method to generate the email" do
          expect(subject).to receive_message_chain(:mailer, :notify_creator_of_updated_threshold_response).with(petition, signature, response).and_return double.as_null_object
          subject.perform(**arguments)
        end
      end

      context "and the signature is not the creator" do
        before do
          allow(signature).to receive(:creator?).and_return(false)
        end

        it "uses the updated response mailer method to generate the email" do
          expect(subject).to receive_message_chain(:mailer, :notify_signer_of_updated_threshold_response).with(petition, signature, response).and_return double.as_null_object
          subject.perform(**arguments)
        end
      end

      it "sends the updated response email" do
        expect {
          described_class.perform_now(**arguments)
        }.to change { ActionMailer::Base.deliveries.size }.by(1)

        expect(ActionMailer::Base.deliveries.last.subject).to start_with("Government has issued a #{response_type} response to")
      end
    end
  end
end
