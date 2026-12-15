require 'rails_helper'
require_relative '../shared_examples'

RSpec.describe Archived::DeliverDebateScheduledEmailJob, type: :job do
  let(:requested_at) { Time.current.change(usec: 0) }
  let(:requested_at_as_string) { requested_at.getutc.iso8601(6) }

  let(:petition) { FactoryBot.create(:archived_petition, :scheduled_for_debate) }
  let(:signature) { FactoryBot.create(:archived_signature, petition: petition) }
  let(:timestamp_name) { 'debate_scheduled' }

  let :arguments do
    {
      signature_ids: [signature.id],
      timestamp_name: timestamp_name,
      petition: petition,
      requested_at: requested_at_as_string
    }
  end

  before do
    petition.set_email_requested_at_for(timestamp_name, to: requested_at)
  end

  it_behaves_like "a job to send an signatory email"

  context "when the signature is the creator" do
    before do
      allow(signature).to receive(:creator?).and_return(true)
      allow(subject).to receive(:signatures_to_email).and_return([signature])
    end

    it "uses the correct mailer method to generate the email" do
      expect(subject).to receive_message_chain(:mailer, :notify_creator_of_debate_scheduled).with(petition, signature).and_return double.as_null_object
      subject.perform(**arguments)
    end
  end

  context "when the signature is not the creator" do
    before do
      allow(signature).to receive(:creator?).and_return(false)
      allow(subject).to receive(:signatures_to_email).and_return([signature])
    end

    it "uses the correct mailer method to generate the email" do
      expect(subject).to receive_message_chain(:mailer, :notify_signer_of_debate_scheduled).with(petition, signature).and_return double.as_null_object
      subject.perform(**arguments)
    end
  end
end
