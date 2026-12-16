require 'rails_helper'

RSpec.describe TimelineHelper, type: :helper do
  let(:petition) { FactoryBot.create(:responded_petition, open_at: 2.months.ago) }
  let(:original_response) { petition.government_response }

  def government_response_events
    helper.petition_timeline(petition.reload) do |events|
      return events.select { |event| event.event == :government_responded }.reverse
    end
  end

  before do
    original_response.update_columns(responded_on: 3.weeks.ago.to_date, created_at: 3.weeks.ago)
  end

  describe "#petition_timeline" do
    context "when there is one Government response" do
      it "includes the response" do
        expect(government_response_events.map(&:context)).to eq([original_response])
      end
    end

    context "when there are multiple Government responses" do
      let!(:revised_response) do
        FactoryBot.create(:government_response, petition: petition, response_type: "revised", responded_on: 2.weeks.ago.to_date, created_at: 2.weeks.ago)
      end

      let!(:corrected_response) do
        FactoryBot.create(:government_response, petition: petition, response_type: "corrected", responded_on: 2.weeks.ago.to_date, created_at: 1.week.ago)
      end

      it "includes all the responses with the latest first" do
        expect(government_response_events.map(&:context)).to eq([corrected_response, revised_response, original_response])
      end

      it "uses the responded on date as the timestamp" do
        expect(government_response_events.map(&:timestamp)).to eq([2.weeks.ago.to_date, 2.weeks.ago.to_date, 3.weeks.ago.to_date])
      end
    end
  end

  describe "#latest_government_response?" do
    let!(:revised_response) do
      FactoryBot.create(:government_response, petition: petition, response_type: "revised", created_at: 1.week.ago)
    end

    before { petition.reload }

    it "returns true for the latest response" do
      expect(helper.latest_government_response?(petition, revised_response)).to eq(true)
    end

    it "returns false for earlier responses" do
      expect(helper.latest_government_response?(petition, original_response)).to eq(false)
    end

    it "uses the responded on date to decide which response is the latest" do
      revised_response.update!(responded_on: original_response.responded_on - 1)
      petition.reload

      expect(helper.latest_government_response?(petition, original_response)).to eq(true)
      expect(helper.latest_government_response?(petition, revised_response)).to eq(false)
    end
  end

  describe "#government_response_heading" do
    context "when there is one Government response" do
      it "returns the existing heading" do
        expect(helper.government_response_heading(petition, original_response)).to eq("Government responded to this petition")
      end
    end

    context "when there are multiple Government responses" do
      let!(:revised_response) do
        FactoryBot.create(:government_response, petition: petition, response_type: "revised", created_at: 2.weeks.ago)
      end

      let!(:corrected_response) do
        FactoryBot.create(:government_response, petition: petition, response_type: "corrected", created_at: 1.week.ago)
      end

      before { petition.reload }

      it "returns the heading for the original response" do
        expect(helper.government_response_heading(petition, original_response)).to eq("Government’s original response to this petition")
      end

      it "returns the heading for a revised response" do
        expect(helper.government_response_heading(petition, revised_response)).to eq("Government’s revised response to this petition")
      end

      it "returns the heading for a corrected response" do
        expect(helper.government_response_heading(petition, corrected_response)).to eq("Government’s corrected response to this petition")
      end
    end
  end
end
