require 'rails_helper'
require_relative '../shared_examples'

RSpec.describe Archived::EmailThresholdResponseJob, type: :job do
  let(:email_requested_at) { Time.current }
  let(:petition) { FactoryBot.create(:archived_petition, :response) }
  let(:signature) { FactoryBot.create(:archived_signature, petition: petition) }
  let(:arguments) { { petition: petition } }

  before do
    petition.set_email_requested_at_for('government_response', to: email_requested_at)
    allow(petition).to receive_message_chain(:signatures_to_email_for, :find_each).and_yield(signature)
  end

  it_behaves_like "job to enqueue signatory mailing jobs"

  context "when sending Government response emails" do
    let(:petition) { FactoryBot.create(:archived_petition, :response) }
    let!(:original_response) { petition.government_response }

    let!(:revised_response) do
      FactoryBot.create(:archived_government_response, petition: petition, response_type: "revised", created_at: 1.minute.from_now)
    end

    before do
      petition.reload
    end

    it "records the number of emails sent against the latest response" do
      expect {
        perform_enqueued_jobs {
          described_class.run_later_tonight(**arguments)
        }
      }.to change {
        revised_response.reload.email_count
      }.from(nil).to(petition.signatures.subscribers)
    end

    it "records when the emails were enqueued against the latest response" do
      expect {
        perform_enqueued_jobs {
          described_class.run_later_tonight(**arguments)
        }
      }.to change {
        revised_response.reload.emails_enqueued_at
      }.from(nil).to(be_within(1.second).of(Time.current))
    end

    it "doesn't record anything against earlier responses" do
      expect {
        perform_enqueued_jobs {
          described_class.run_later_tonight(**arguments)
        }
      }.not_to change {
        original_response.reload.emails_enqueued_at
      }
    end
  end
end
