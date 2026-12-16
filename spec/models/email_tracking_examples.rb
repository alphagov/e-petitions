RSpec.shared_examples_for "a model with email tracking" do
  let(:factory) { described_class.model_name.singular.to_sym }
  let(:tracked_from) { described_class.email_count_tracked_from }

  it { is_expected.to have_db_column(:email_count).of_type(:integer) }
  it { is_expected.to have_db_column(:emails_requested_at).of_type(:datetime) }
  it { is_expected.to have_db_column(:emails_enqueued_at).of_type(:datetime) }

  it "sets the time that email counts were first tracked from" do
    expect(tracked_from).to be_a(Time)
  end

  describe "#emails_pending?" do
    let(:email) { FactoryBot.build(factory, created_at: tracked_from + 1.day) }

    context "when the emails have not been requested" do
      it "returns false" do
        expect(email.emails_pending?).to eq(false)
      end
    end

    context "when the emails have been requested but not enqueued" do
      before { email.emails_requested_at = tracked_from + 2.days }

      it "returns true" do
        expect(email.emails_pending?).to eq(true)
      end
    end

    context "when the emails have been enqueued since they were requested" do
      before do
        email.emails_requested_at = tracked_from + 2.days
        email.emails_enqueued_at = tracked_from + 3.days
      end

      it "returns false" do
        expect(email.emails_pending?).to eq(false)
      end
    end

    context "when the emails have been requested again after being enqueued" do
      before do
        email.emails_requested_at = tracked_from + 4.days
        email.emails_enqueued_at = tracked_from + 3.days
      end

      it "returns true" do
        expect(email.emails_pending?).to eq(true)
      end
    end
  end

  describe "#emails_status_unknown?" do
    context "when the record was created before email counts were tracked" do
      let(:email) { FactoryBot.build(factory, created_at: tracked_from - 1.day) }

      it "returns true" do
        expect(email.emails_status_unknown?).to eq(true)
      end

      it "returns false if the emails have been requested" do
        email.emails_requested_at = tracked_from + 1.day
        expect(email.emails_status_unknown?).to eq(false)
      end

      it "returns false if the emails have been enqueued" do
        email.emails_enqueued_at = tracked_from + 1.day
        expect(email.emails_status_unknown?).to eq(false)
      end
    end

    context "when the record was created after email counts were tracked" do
      let(:email) { FactoryBot.build(factory, created_at: tracked_from + 1.day) }

      it "returns false" do
        expect(email.emails_status_unknown?).to eq(false)
      end
    end

    context "when the time that email counts were tracked from hasn't been set" do
      let(:email) { FactoryBot.build(factory, created_at: Time.current) }

      before do
        allow(described_class).to receive(:email_count_tracked_from).and_return(nil)
      end

      it "raises an error" do
        expect {
          email.emails_status_unknown?
        }.to raise_error(NotImplementedError, "#{described_class.name} must set email_count_tracked_from")
      end
    end
  end
end
