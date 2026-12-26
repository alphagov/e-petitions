require 'rails_helper'
require_relative '../email_tracking_examples'

RSpec.describe Archived::GovernmentResponse, type: :model do
  it "has a valid factory" do
    expect(FactoryBot.build(:archived_government_response)).to be_valid
  end

  describe "schema" do
    it { is_expected.to have_db_column(:petition_id).of_type(:integer) }
    it { is_expected.to have_db_column(:summary).of_type(:string).with_options(limit: 500, null: false) }
    it { is_expected.to have_db_column(:details).of_type(:text) }
    it { is_expected.to have_db_column(:responded_on).of_type(:date) }
    it { is_expected.to have_db_column(:response_type).of_type(:string).with_options(limit: 20) }
    it { is_expected.to have_db_column(:created_at).of_type(:datetime).with_options(null: false) }
    it { is_expected.to have_db_column(:updated_at).of_type(:datetime).with_options(null: false) }
  end

  describe "associations" do
    it { is_expected.to belong_to(:petition).touch(true) }
  end

  describe "indexes" do
    it { is_expected.to have_db_index([:petition_id, :created_at]) }
  end

  describe "validations" do
    subject { FactoryBot.build(:archived_government_response) }

    it { is_expected.to validate_presence_of(:petition) }
    it { is_expected.to validate_presence_of(:summary) }
    it { is_expected.to validate_length_of(:summary).is_at_most(500) }
    it { is_expected.to validate_length_of(:details).is_at_most(10000) }
  end

  describe "callbacks" do
    context "when the Government response is created" do
      let(:petition) { FactoryBot.create(:archived_petition, :awaiting) }
      let(:government_response) { FactoryBot.build(:archived_government_response, petition: petition) }
      let(:now) { Time.current }

      it "updates the government_response_at timestamp" do
        expect {
          government_response.save!
        }.to change {
          petition.reload.government_response_at
        }.from(nil).to(be_within(1.second).of(now))
      end

      it "updates the response state" do
        expect {
          government_response.save!
        }.to change {
          petition.reload.response_state
        }.from("awaiting").to("responded")
      end
    end

    context "when the Government response is deleted" do
      let(:government_response) { petition.government_response }

      context "and the petition has more than 10,000 signatures" do
        let(:petition) { FactoryBot.create(:archived_petition, :response, government_response_at: 1.week.ago, response_threshold_reached_at: 6.months.ago) }

        it "updates the government_response_at timestamp" do
          expect {
            government_response.destroy!
          }.to change {
            petition.reload.government_response_at
          }.from(be_within(1.second).of(1.week.ago)).to(nil)
        end

        it "updates the response state" do
          expect {
            government_response.destroy!
          }.to change {
            petition.reload.response_state
          }.from("responded").to("awaiting")
        end
      end

      context "and the petition has less than 10,000 signatures" do
        let(:petition) { FactoryBot.create(:archived_petition, :response, government_response_at: 1.week.ago, response_threshold_reached_at: nil) }

        it "updates the government_response_at timestamp" do
          expect {
            government_response.destroy!
          }.to change {
            petition.reload.government_response_at
          }.from(be_within(1.second).of(1.week.ago)).to(nil)
        end

        it "updates the response state" do
          expect {
            government_response.destroy!
          }.to change {
            petition.reload.response_state
          }.from("responded").to("pending")
        end
      end
    end
  end
  describe "response type" do
    context "when it's the first response for the petition" do
      subject { FactoryBot.build(:archived_government_response) }

      it "is the original response" do
        expect(subject).to be_original
      end

      it "doesn't require a response type" do
        subject.response_type = nil
        expect(subject).to be_valid
      end
    end

    context "when there's an existing response for the petition" do
      let(:petition) { FactoryBot.create(:archived_petition, :response, government_response_at: 1.hour.ago, response_threshold_reached_at: 2.weeks.ago) }

      subject { FactoryBot.build(:archived_government_response, petition: petition) }

      it "isn't the original response" do
        expect(subject).not_to be_original
      end

      it "requires a response type" do
        subject.response_type = nil
        expect(subject).not_to be_valid
        expect(subject.errors[:response_type]).to include("Response type must be selected")
      end

      it "treats a blank response type as missing" do
        subject.response_type = ""
        expect(subject).not_to be_valid
        expect(subject.response_type).to be_nil
      end

      it "allows a revised response" do
        subject.response_type = "revised"
        expect(subject).to be_valid
      end

      it "allows a corrected response" do
        subject.response_type = "corrected"
        expect(subject).to be_valid
      end

      it "doesn't allow other response types" do
        subject.response_type = "amended"
        expect(subject).not_to be_valid
        expect(subject.errors[:response_type]).to include("Response type is not valid")
      end

      it "keeps the existing response as the original response" do
        original_response = petition.government_response
        subject.update!(response_type: "revised")
        expect(original_response.reload).to be_original
      end
    end
  end

  describe "deleting a response when there are other responses" do
    let(:petition) { FactoryBot.create(:archived_petition, :response, government_response_at: 1.hour.ago, response_threshold_reached_at: 2.weeks.ago) }
    let!(:original_response) { petition.government_response }
    let!(:revised_response) { FactoryBot.create(:archived_government_response, petition: petition, response_type: "revised", responded_on: original_response.responded_on + 1) }

    before do
      petition.set_email_requested_at_for("government_response", to: 1.day.ago)
    end

    it "doesn't change the government_response_at timestamp" do
      expect {
        revised_response.destroy!
      }.not_to change {
        petition.reload.government_response_at
      }
    end

    it "doesn't change the response state" do
      expect {
        revised_response.destroy!
      }.not_to change {
        petition.reload.response_state
      }.from("responded")
    end

    it "doesn't change the email requested timestamp" do
      expect {
        revised_response.destroy!
      }.not_to change {
        petition.reload.get_email_requested_at_for("government_response")
      }
    end
  end

  it_behaves_like "a model with email tracking"

  describe "saving a response without a responded on date" do
    let(:petition) { FactoryBot.create(:archived_petition, government_response_at: 1.week.ago) }
    let(:government_response) { FactoryBot.build(:archived_government_response, petition: petition, responded_on: nil) }

    it "stores the default responded on date" do
      government_response.save!
      expect(government_response.reload.read_attribute(:responded_on)).to eq(government_response.responded_on)
      expect(government_response.read_attribute(:responded_on)).to be_present
    end
  end
end
