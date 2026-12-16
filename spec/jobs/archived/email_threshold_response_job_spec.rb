require 'rails_helper'
require_relative '../shared_examples'

RSpec.describe Archived::EmailThresholdResponseJob, type: :job do
  let(:email_requested_at) { Time.current }
  let(:petition) { FactoryBot.create(:archived_petition, :response) }
  let(:signature) { FactoryBot.create(:archived_signature, petition: petition) }
  let(:response) { petition.government_response }
  let(:arguments) { { petition: petition, response: response } }

  before do
    petition.set_email_requested_at_for('government_response', to: email_requested_at)
    allow(petition).to receive_message_chain(:signatures_to_email_for, :find_each).and_yield(signature)
  end

  it_behaves_like "job to enqueue signatory mailing jobs", -> {
    subject.perform(petition: petition, response: response, requested_at: requested_at_as_string)
  }

  context "when sending Government response emails" do
    let!(:original_response) { petition.government_response }

    let!(:revised_response) do
      FactoryBot.create(:archived_government_response, petition: petition, response_type: "revised", responded_on: original_response.responded_on + 1)
    end

    let(:response) { revised_response }

    before do
      petition.reload
    end

    it "records the number of emails sent against the response" do
      expect {
        perform_enqueued_jobs {
          described_class.run_later_tonight(**arguments)
        }
      }.to change {
        revised_response.reload.email_count
      }.from(nil).to(petition.signatures.subscribers)
    end

    it "records when the emails were enqueued against the response" do
      expect {
        perform_enqueued_jobs {
          described_class.run_later_tonight(**arguments)
        }
      }.to change {
        revised_response.reload.emails_enqueued_at
      }.from(nil).to(be_within(1.second).of(Time.current))
    end

    it "doesn't record anything against other responses" do
      expect {
        perform_enqueued_jobs {
          described_class.run_later_tonight(**arguments)
        }
      }.not_to change {
        original_response.reload.emails_enqueued_at
      }
    end
  end

  context "when the response has been deleted" do
    let!(:original_response) { petition.government_response }

    let!(:revised_response) do
      FactoryBot.create(:archived_government_response, petition: petition, response_type: "revised", responded_on: original_response.responded_on + 1)
    end

    let(:response) { revised_response }

    before do
      described_class.run_later_tonight(**arguments)
      revised_response.destroy
    end

    it "doesn't raise an error" do
      expect {
        perform_enqueued_jobs
      }.not_to raise_error
    end

    it "doesn't send any email" do
      expect {
        perform_enqueued_jobs
      }.not_to change { deliveries.size }
    end
  end
end
