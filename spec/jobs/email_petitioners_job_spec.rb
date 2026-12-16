require 'rails_helper'
require_relative 'shared_examples'

RSpec.describe EmailPetitionersJob, type: :job do
  let(:email_requested_at) { Time.current }
  let(:petition) { FactoryBot.create(:open_petition) }
  let!(:signature) { FactoryBot.create(:validated_signature, petition: petition) }
  let(:email) { FactoryBot.create(:petition_email, petition: petition) }
  let(:arguments) { { petition: petition, email: email } }

  before do
    petition.set_email_requested_at_for('petition_email', to: email_requested_at)
  end

  it_behaves_like "job to enqueue signatory mailing jobs", -> {
    subject.perform(petition: petition, email: email, requested_at: requested_at_as_string)
  }

  context "when sending related activity emails" do
    it "records the number of emails sent" do
      expect {
        perform_enqueued_jobs {
          described_class.run_later_tonight(**arguments)
        }
      }.to change {
        email.reload.email_count
      }.from(nil).to(2)
    end

    it "records when the emails were enqueued by" do
      expect {
        perform_enqueued_jobs {
          described_class.run_later_tonight(**arguments)
        }
      }.to change {
        email.reload.emails_enqueued_at
      }.from(nil).to(be_within(1.second).of(Time.current))
    end
  end

  context "when batching the signatures" do
    let(:requested_at) { Time.current.change(usec: 0) }
    let(:job_arguments) { { petition: petition, email: email, requested_at: requested_at.getutc.iso8601(6) } }
    let(:signature_ids) { enqueued_jobs.map { |job| job[:args].first["signature_ids"] } }

    before do
      petition.set_email_requested_at_for('petition_email', to: requested_at)
      FactoryBot.create_list(:validated_signature, 2, petition: petition)
      FactoryBot.create(:validated_signature, petition: petition, notify_by_email: false)
    end

    it "enqueues one job per batch of subscribed signatures" do
      subject.batch_size = 3
      subject.perform(**job_arguments)

      expected_ids = petition.signatures.validated.subscribed.order(:id).ids
      expect(expected_ids.size).to eq(4) # 2 created here, `signature` and the creator - not the unsubscribed one
      expect(signature_ids).to eq(expected_ids.each_slice(3).to_a)
    end
  end

  context "when the petition email has been deleted" do
    before do
      email.destroy
    end

    it "enqueues a job" do
      described_class.run_later_tonight(**arguments)
      expect(enqueued_jobs.size).to eq(1)
    end

    it "doesn't raise an error" do
      expect {
        perform_enqueued_jobs {
          described_class.run_later_tonight(**arguments)
        }
      }.not_to raise_error
    end

    it "doesn't send any email" do
      expect {
        perform_enqueued_jobs {
          described_class.run_later_tonight(**arguments)
        }
      }.not_to change { deliveries.size }
    end
  end
end
