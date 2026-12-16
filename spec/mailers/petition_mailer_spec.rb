require "rails_helper"

RSpec.describe PetitionMailer, type: :mailer do
  let :attributes do
    {
      action: "Allow organic vegetable vans to use red diesel",
      background: "Add vans to permitted users of red diesel",
      additional_details: "To promote organic vegetables",
      creator_name: "Barry Butler",
      creator_email: "bazbutler@gmail.com"
    }
  end

  let(:creator) { petition.creator }
  let(:pending_signature) { FactoryBot.create(:pending_signature, name: "Alice Smith", email: "alice@example.com", petition: petition) }
  let(:validated_signature) { FactoryBot.create(:validated_signature, name: "Bob Jones", email: "bob@example.com", petition: petition) }
  let(:subject_prefix) { "HM Government & Parliament Petitions" }

  describe "notifying creator that moderation is delayed" do
    let(:petition) { FactoryBot.create(:sponsored_petition, attributes) }
    let(:subject) { "Moderation of your petition is delayed" }
    let(:body) { "Sorry, but moderation of your petition is delayed for reasons." }
    let(:mail) { PetitionMailer.notify_creator_that_moderation_is_delayed(creator, subject, body) }

    it "is sent to the right address" do
      expect(mail.to).to eq(%w[bazbutler@gmail.com])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end

    it "has an appropriate subject heading" do
      expect(mail).to have_subject("Moderation of your petition is delayed")
    end

    it "is addressed to the creator" do
      expect(mail).to have_body_text("Dear Barry Butler,")
    end

    it "informs the creator of the change" do
      expect(mail).to have_body_text("Sorry, but moderation of your petition is delayed for reasons.")
    end
  end

  describe "notifying creator of publication" do
    let(:petition) { FactoryBot.create(:sponsored_petition, attributes) }
    let(:mail) { PetitionMailer.notify_creator_that_petition_is_published(creator) }

    before do
      petition.publish!
    end

    it "is sent to the right address" do
      expect(mail.to).to eq(%w[bazbutler@gmail.com])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end

    it "has an appropriate subject heading" do
      expect(mail).to have_subject('We published your petition “Allow organic vegetable vans to use red diesel”')
    end

    it "is addressed to the creator" do
      expect(mail).to have_body_text("Dear Barry Butler,")
    end

    it "informs the creator of the publication" do
      expect(mail).to have_body_text("We published the petition you created")
    end
  end

  describe "notifying sponsor of publication" do
    let(:petition) { FactoryBot.create(:sponsored_petition, attributes) }
    let(:mail) { PetitionMailer.notify_sponsor_that_petition_is_published(sponsor) }
    let(:sponsor) do
      FactoryBot.create(:validated_signature,
        name: "Laura Palmer",
        email: "laura@red-room.example.com",
        petition: petition
      )
    end

    before do
      petition.publish!
    end

    it "is sent to the right address" do
      expect(mail.to).to eq(%w[laura@red-room.example.com])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end

    it "has an appropriate subject heading" do
      expect(mail).to have_subject('We published the petition “Allow organic vegetable vans to use red diesel” that you supported')
    end

    it "is addressed to the sponsor" do
      expect(mail).to have_body_text("Dear Laura Palmer,")
    end

    it "informs the sponsor of the publication" do
      expect(mail).to have_body_text("We published the petition you supported")
    end
  end

  describe "notifying creator of rejection" do
    let(:petition) { FactoryBot.create(:sponsored_petition, attributes) }
    let(:mail) { PetitionMailer.notify_creator_that_petition_was_rejected(creator) }

    context "when rejecting for normal reasons" do
      before do
        petition.reject!(code: "duplicate")
      end

      it "is sent to the right address" do
        expect(mail.to).to eq(%w[bazbutler@gmail.com])
        expect(mail.cc).to be_blank
        expect(mail.bcc).to be_blank
      end

      it "has an appropriate subject heading" do
        expect(mail).to have_subject('We rejected your petition “Allow organic vegetable vans to use red diesel”')
      end

      it "is addressed to the creator" do
        expect(mail).to have_body_text("Dear Barry Butler,")
      end

      it "informs the creator of the rejection" do
        expect(mail).to have_body_text("Sorry, we can’t accept your petition")
      end
    end

    context "when there are further details" do
      before do
        petition.reject!(code: "irrelevant", details: "Please stop trolling us" )
      end

      it "includes those details in the email" do
        expect(mail).to have_body_text("Please stop trolling us")
      end
    end

    context "when rejecting for reason that cause the petition to be hidden" do
      before do
        petition.reject!(code: "offensive")
      end

      it "doesn't include a link to the petition" do
        expect(mail).not_to have_body_text("Click this link to see the rejected petition")
      end
    end
  end

  describe "notifying sponsor of rejection" do
    let(:petition) { FactoryBot.create(:sponsored_petition, attributes) }
    let(:mail) { PetitionMailer.notify_sponsor_that_petition_was_rejected(sponsor) }
    let(:sponsor) do
      FactoryBot.create(:validated_signature,
        name: "Laura Palmer",
        email: "laura@red-room.example.com",
        petition: petition
      )
    end

    context "when rejecting for normal reasons" do
      before do
        petition.reject!(code: "duplicate")
      end

      it "is sent to the right address" do
        expect(mail.to).to eq(%w[laura@red-room.example.com])
        expect(mail.cc).to be_blank
        expect(mail.bcc).to be_blank
      end

      it "has an appropriate subject heading" do
        expect(mail).to have_subject('We rejected the petition “Allow organic vegetable vans to use red diesel” that you supported')
      end

      it "is addressed to the sponsor" do
        expect(mail).to have_body_text("Dear Laura Palmer,")
      end

      it "informs the sponsor of the publication" do
        expect(mail).to have_body_text("Sorry, we can’t accept the petition you supported")
      end
    end

    context "when there are further details" do
      before do
        petition.reject!(code: "irrelevant", details: "Please stop trolling us" )
      end

      it "includes those details in the email" do
        expect(mail).to have_body_text("Please stop trolling us")
      end
    end

    context "when rejecting for reason that cause the petition to be hidden" do
      before do
        petition.reject!(code: "offensive")
      end

      it "doesn't include a link to the petition" do
        expect(mail).not_to have_body_text("Click this link to see the rejected petition")
      end
    end
  end

  describe "notifying creator of closing date change" do
    let(:petition) { FactoryBot.create(:open_petition, attributes) }
    let(:mail) { PetitionMailer.notify_creator_of_closing_date_change(creator, [petition], 3) }

    before do
      allow(Parliament).to receive(:dissolution_at).and_return(2.weeks.from_now)
      allow(Parliament).to receive(:registration_closed_at).and_return(4.weeks.from_now)
      allow(Parliament).to receive(:election_date).and_return(6.weeks.from_now.to_date)
    end

    it "is sent to the right address" do
      expect(mail.to).to eq(%w[bazbutler@gmail.com])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end

    it "has an appropriate subject heading" do
      expect(mail).to have_subject("We’re closing your petition early")
    end

    it "is addressed to the creator" do
      expect(mail).to have_body_text("Dear Barry Butler,")
    end

    it "informs the creator of the change" do
      expect(mail).to have_body_text("the closing date for your petition has changed")
    end

    it "includes the number of remaining petitions" do
      expect(mail).to have_body_text("Plus another 3 petitions")
    end
  end

  describe "notifying signer of closing date change" do
    let(:petition) { FactoryBot.create(:open_petition, attributes) }
    let(:mail) { PetitionMailer.notify_signer_of_closing_date_change(validated_signature, [petition], 15) }

    before do
      petition.publish!
      allow(Parliament).to receive(:dissolution_at).and_return(2.weeks.from_now)
      allow(Parliament).to receive(:registration_closed_at).and_return(4.weeks.from_now)
      allow(Parliament).to receive(:election_date).and_return(6.weeks.from_now.to_date)
    end

    it "is sent to the right address" do
      expect(mail.to).to eq(%w[bob@example.com])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end

    it "has an appropriate subject heading" do
      expect(mail).to have_subject("We’re closing petitions early")
    end

    it "is addressed to the creator" do
      expect(mail).to have_body_text("Dear Bob Jones,")
    end

    it "informs the creator of the change" do
      expect(mail).to have_body_text("the closing date for the petition you signed has changed")
    end

    it "includes the number of remaining petitions" do
      expect(mail).to have_body_text("Plus another 15 petitions")
    end
  end

  describe "notifying creator of their sponsored petition being stopped" do
    let(:petition) { FactoryBot.create(:sponsored_petition, attributes) }
    let(:mail) { PetitionMailer.notify_creator_of_sponsored_petition_being_stopped(creator) }

    it "is sent to the right address" do
      expect(mail.to).to eq(%w[bazbutler@gmail.com])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end

    it "has an appropriate subject heading" do
      expect(mail).to have_subject("We’ve stopped your petition early")
    end

    it "is addressed to the creator" do
      expect(mail).to have_body_text("Dear Barry Butler,")
    end

    it "informs the creator of the change" do
      expect(mail).to have_body_text("We’re very sorry that we didn’t have time to check your petition before this happened")
    end
  end

  describe "notifying creator of their validated petition being stopped" do
    let(:petition) { FactoryBot.create(:validated_petition, attributes) }
    let(:mail) { PetitionMailer.notify_creator_of_validated_petition_being_stopped(creator) }

    it "is sent to the right address" do
      expect(mail.to).to eq(%w[bazbutler@gmail.com])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end

    it "has an appropriate subject heading" do
      expect(mail).to have_subject("We’ve stopped your petition early")
    end

    it "is addressed to the creator" do
      expect(mail).to have_body_text("Dear Barry Butler,")
    end

    it "informs the creator of the change" do
      expect(mail).to have_body_text("We’re very sorry that you didn’t have time to collect your five signatures before this happened")
    end
  end

  describe "gathering sponsors for petition" do
    let(:petition) { FactoryBot.create(:pending_petition, attributes) }

    subject(:mail) { described_class.gather_sponsors_for_petition(petition) }

    it "has the correct subject" do
      expect(mail).to have_subject(%{Get supporters for: “Allow organic vegetable vans to use red diesel”})
    end

    it "has the addresses the creator by name" do
      expect(mail).to have_body_text("Dear Barry Butler,")
    end

    it "sends it only to the petition creator" do
      expect(mail.to).to eq(%w[bazbutler@gmail.com])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end

    it "includes a link to pass on to potential sponsors to have them support the petition" do
      expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}/sponsors/new\?token=#{petition.sponsor_token}])
    end

    it "includes the petition action" do
      expect(mail).to have_body_text(%r[Allow organic vegetable vans to use red diesel])
    end

    it "includes the petition background" do
      expect(mail).to have_body_text(%r[Add vans to permitted users of red diesel])
    end

    it "includes the petition additional details" do
      expect(mail).to have_body_text(%r[To promote organic vegetables])
    end

    it "includes information about moderation" do
      expect(mail).to have_body_text(%r[Once you’ve gained five signatures])
    end

    it "includes information about how long the moderation will take" do
      expect(mail).to have_body_text(%r[This can take up to 10 working days])
    end

    it "does not includes information about delayed moderation" do
      expect(mail).not_to have_body_text(%r[We currently have a very large number of petitions to check])
    end

    context "when a BCC address is passed" do
      subject(:mail) { described_class.gather_sponsors_for_petition(petition, Site.feedback_email) }

      it "adds the BCC address to the email" do
        expect(mail.bcc).to eq(%w[petitionscommittee@parliament.uk])
      end
    end
  end

  describe "gathering sponsors for petition with a moderation delay" do
    let(:petition) { FactoryBot.create(:pending_petition, attributes) }

    subject(:mail) { described_class.gather_sponsors_for_petition_with_delay(petition) }

    it "has the correct subject" do
      expect(mail).to have_subject(%{Get supporters for: “Allow organic vegetable vans to use red diesel”})
    end

    it "has the addresses the creator by name" do
      expect(mail).to have_body_text("Dear Barry Butler,")
    end

    it "sends it only to the petition creator" do
      expect(mail.to).to eq(%w[bazbutler@gmail.com])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end

    it "includes a link to pass on to potential sponsors to have them support the petition" do
      expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}/sponsors/new\?token=#{petition.sponsor_token}])
    end

    it "includes the petition action" do
      expect(mail).to have_body_text(%r[Allow organic vegetable vans to use red diesel])
    end

    it "includes the petition background" do
      expect(mail).to have_body_text(%r[Add vans to permitted users of red diesel])
    end

    it "includes the petition additional details" do
      expect(mail).to have_body_text(%r[To promote organic vegetables])
    end

    it "includes information about moderation" do
      expect(mail).to have_body_text(%r[Once you’ve gained five signatures])
    end

    it "doesn't includes information about how long the moderation will take" do
      expect(mail).not_to have_body_text(%r[This can take up to 10 working days])
    end

    it "includes information about delayed moderation" do
      expect(mail).to have_body_text(%r[We currently have a very large number of petitions to check])
    end

    context "when a BCC address is passed" do
      subject(:mail) { described_class.gather_sponsors_for_petition(petition, Site.feedback_email) }

      it "adds the BCC address to the email" do
        expect(mail.bcc).to eq(%w[petitionscommittee@parliament.uk])
      end
    end
  end

  describe "notifying signature of debate outcome" do
    let(:petition) { FactoryBot.create(:open_petition, attributes) }

    context "when the signature is the creator" do
      let(:signature) { petition.creator }
      subject(:mail) { described_class.notify_creator_of_debate_outcome(petition, signature) }

      shared_examples_for "a debate outcome email" do
        it "addresses the signatory by name" do
          expect(mail).to have_body_text("Dear Barry Butler,")
        end

        it "sends it only to the creator" do
          expect(mail.to).to eq(%w[bazbutler@gmail.com])
          expect(mail.cc).to be_blank
          expect(mail.bcc).to be_blank
        end

        it "includes a link to the petition page" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}])
        end

        it "includes the petition action" do
          expect(mail).to have_body_text(%r[Allow organic vegetable vans to use red diesel])
        end

        it "includes an unsubscribe link" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe\?token=#{signature.unsubscribe_token}])
        end

        it "has a List-Unsubscribe header" do
          expect(mail).to have_header("List-Unsubscribe", "<https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe?token=#{signature.unsubscribe_token}>")
        end

        it "has a List-Unsubscribe-Post header" do
          expect(mail).to have_header("List-Unsubscribe-Post", "List-Unsubscribe=One-Click")
        end
      end

      shared_examples_for "a positive debate outcome email" do
        it "has the correct subject" do
          expect(mail).to have_subject("Parliament debated “Allow organic vegetable vans to use red diesel”")
        end

        it "has the positive message in the body" do
          expect(mail).to have_body_text("Parliament debated your petition")
        end
      end

      shared_examples_for "a negative debate outcome email" do
        it "has the correct subject" do
          expect(mail).to have_subject('Parliament didn’t debate “Allow organic vegetable vans to use red diesel”')
        end

        it "has the negative message in the body" do
          expect(mail).to have_body_text("The Petitions Committee decided not to debate your petition")
        end
      end

      context "when the debate outcome is positive" do
        context "when the debate outcome is not filled out" do
          before do
            FactoryBot.create(:debate_outcome, petition: petition)
          end

          it_behaves_like "a debate outcome email"
          it_behaves_like "a positive debate outcome email"
        end

        context "when the debate outcome is filled out" do
          before do
            FactoryBot.create(:debate_outcome,
              debated_on: "2015-09-24",
              overview: "Discussion of the 2015 Christmas Adjournment",
              transcript_url: "http://www.publications.parliament.uk/pa/cm201509/cmhansrd/cm20150924/debtext/20150924-0003.htm#2015092449#000001",
              video_url: "http://parliamentlive.tv/event/index/20150924000001",
              debate_pack_url: "http://researchbriefings.parliament.uk/ResearchBriefing/Summary/CDP-2015-0001",
              public_engagement_url: "https://committees.parliament.uk/public-engagement",
              debate_summary_url: "https://ukparliament.shorthandstories.com/about-a-petition",
              petition: petition,
            )
          end

          it_behaves_like "a debate outcome email"
          it_behaves_like "a positive debate outcome email"

          it "includes the debate outcome overview" do
            expect(mail).to have_body_text(%r[Discussion of the 2015 Christmas Adjournment])
          end

          it "includes a link to the transcript of the debate" do
            expect(mail).to have_body_text(%r[http://www.publications.parliament.uk/pa/cm201509/cmhansrd/cm20150924/debtext/20150924-0003.htm#2015092449#000001])
          end

          it "includes a link to the video of the debate" do
            expect(mail).to have_body_text(%r[http://parliamentlive.tv/event/index/20150924000001])
          end
        end
      end

      context "when the debate outcome is negative" do
        context "when the debate outcome is not filled out" do
          before do
            FactoryBot.create(:debate_outcome, debated: false, petition: petition)
          end

          it_behaves_like "a debate outcome email"
          it_behaves_like "a negative debate outcome email"
        end

        context "when the debate outcome is filled out" do
          before do
            FactoryBot.create(:debate_outcome,
              debated: false,
              overview: "Discussion of the 2015 Christmas Adjournment",
              petition: petition
            )
          end

          it_behaves_like "a debate outcome email"
          it_behaves_like "a negative debate outcome email"

          it "includes the debate outcome overview" do
            expect(mail).to have_body_text(%r[Discussion of the 2015 Christmas Adjournment])
          end
        end
      end
    end

    context "when the signature is not the creator" do
      let(:signature) { FactoryBot.create(:validated_signature, petition: petition, name: "Laura Palmer", email: "laura@red-room.example.com") }
      subject(:mail) { described_class.notify_signer_of_debate_outcome(petition, signature) }

      shared_examples_for "a debate outcome email" do
        it "addresses the signatory by name" do
          expect(mail).to have_body_text("Dear Laura Palmer,")
        end

        it "sends it only to the signatory" do
          expect(mail.to).to eq(%w[laura@red-room.example.com])
          expect(mail.cc).to be_blank
          expect(mail.bcc).to be_blank
        end

        it "includes a link to the petition page" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}])
        end

        it "includes the petition action" do
          expect(mail).to have_body_text(%r[Allow organic vegetable vans to use red diesel])
        end

        it "includes an unsubscribe link" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe\?token=#{signature.unsubscribe_token}])
        end

        it "has a List-Unsubscribe header" do
          expect(mail).to have_header("List-Unsubscribe", "<https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe?token=#{signature.unsubscribe_token}>")
        end

        it "has a List-Unsubscribe-Post header" do
          expect(mail).to have_header("List-Unsubscribe-Post", "List-Unsubscribe=One-Click")
        end
      end

      shared_examples_for "a positive debate outcome email" do
        it "has the correct subject" do
          expect(mail).to have_subject("Parliament debated “Allow organic vegetable vans to use red diesel”")
        end

        it "has the positive message in the body" do
          expect(mail).to have_body_text("Parliament debated the petition you signed")
        end
      end

      shared_examples_for "a negative debate outcome email" do
        it "has the correct subject" do
          expect(mail).to have_subject("Parliament didn’t debate “Allow organic vegetable vans to use red diesel”")
        end

        it "has the negative message in the body" do
          expect(mail).to have_body_text("The Petitions Committee decided not to debate the petition you signed")
        end
      end

      context "when the debate outcome is positive" do
        context "when the debate outcome is not filled out" do
          before do
            FactoryBot.create(:debate_outcome, petition: petition)
          end

          it_behaves_like "a debate outcome email"
          it_behaves_like "a positive debate outcome email"
        end

        context "when the debate outcome is filled out" do
          before do
            FactoryBot.create(:debate_outcome,
              debated_on: "2015-09-24",
              overview: "Discussion of the 2015 Christmas Adjournment",
              transcript_url: "http://www.publications.parliament.uk/pa/cm201509/cmhansrd/cm20150924/debtext/20150924-0003.htm#2015092449#000001",
              video_url: "http://parliamentlive.tv/event/index/20150924000001",
              debate_pack_url: "http://researchbriefings.parliament.uk/ResearchBriefing/Summary/CDP-2015-0001",
              public_engagement_url: "https://committees.parliament.uk/public-engagement",
              debate_summary_url: "https://ukparliament.shorthandstories.com/about-a-petition",
              petition: petition,
            )
          end

          it_behaves_like "a debate outcome email"
          it_behaves_like "a positive debate outcome email"

          it "includes the debate outcome overview" do
            expect(mail).to have_body_text(%r[Discussion of the 2015 Christmas Adjournment])
          end

          it "includes a link to the transcript of the debate" do
            expect(mail).to have_body_text(%r[http://www.publications.parliament.uk/pa/cm201509/cmhansrd/cm20150924/debtext/20150924-0003.htm#2015092449#000001])
          end

          it "includes a link to the video of the debate" do
            expect(mail).to have_body_text(%r[http://parliamentlive.tv/event/index/20150924000001])
          end
        end
      end

      context "when the debate outcome is negative" do
        context "when the debate outcome is not filled out" do
          before do
            FactoryBot.create(:debate_outcome, debated: false, petition: petition)
          end

          it_behaves_like "a debate outcome email"
          it_behaves_like "a negative debate outcome email"
        end

        context "when the debate outcome is filled out" do
          before do
            FactoryBot.create(:debate_outcome,
              debated: false,
              overview: "Discussion of the 2015 Christmas Adjournment",
              petition: petition
            )
          end

          it_behaves_like "a debate outcome email"
          it_behaves_like "a negative debate outcome email"

          it "includes the debate outcome overview" do
            expect(mail).to have_body_text(%r[Discussion of the 2015 Christmas Adjournment])
          end
        end
      end
    end
  end

  describe "notifying signature of a negative debate outcome" do
    let(:petition) { FactoryBot.create(:open_petition, attributes) }

    context "when the signature is the creator" do
      let(:signature) { petition.creator }
      subject(:mail) { described_class.notify_creator_of_negative_debate_outcome(petition, signature) }

      shared_examples_for "a debate outcome email" do
        it "addresses the signatory by name" do
          expect(mail).to have_body_text("Dear Barry Butler,")
        end

        it "sends it only to the creator" do
          expect(mail.to).to eq(%w[bazbutler@gmail.com])
          expect(mail.cc).to be_blank
          expect(mail.bcc).to be_blank
        end

        it "includes a link to the petition page" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}])
        end

        it "includes the petition action" do
          expect(mail).to have_body_text(%r[Allow organic vegetable vans to use red diesel])
        end

        it "includes an unsubscribe link" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe\?token=#{signature.unsubscribe_token}])
        end

        it "has a List-Unsubscribe header" do
          expect(mail).to have_header("List-Unsubscribe", "<https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe?token=#{signature.unsubscribe_token}>")
        end

        it "has a List-Unsubscribe-Post header" do
          expect(mail).to have_header("List-Unsubscribe-Post", "List-Unsubscribe=One-Click")
        end
      end

      shared_examples_for "a negative debate outcome email" do
        it "has the correct subject" do
          expect(mail).to have_subject('Parliament didn’t debate “Allow organic vegetable vans to use red diesel”')
        end

        it "has the negative message in the body" do
          expect(mail).to have_body_text("The Petitions Committee decided not to debate your petition")
        end
      end

      context "when the debate outcome is not filled out" do
        before do
          FactoryBot.create(:debate_outcome, petition: petition)
        end

        it_behaves_like "a debate outcome email"
        it_behaves_like "a negative debate outcome email"
      end

      context "when the debate outcome is filled out" do
        before do
          FactoryBot.create(:debate_outcome,
            debated_on: "2015-09-24",
            overview: "Discussion of the 2015 Christmas Adjournment",
            transcript_url: "http://www.publications.parliament.uk/pa/cm201509/cmhansrd/cm20150924/debtext/20150924-0003.htm#2015092449#000001",
            video_url: "http://parliamentlive.tv/event/index/20150924000001",
            debate_pack_url: "http://researchbriefings.parliament.uk/ResearchBriefing/Summary/CDP-2015-0001",
            public_engagement_url: "https://committees.parliament.uk/public-engagement",
            debate_summary_url: "https://ukparliament.shorthandstories.com/about-a-petition",
            petition: petition,
          )
        end

        it_behaves_like "a debate outcome email"
        it_behaves_like "a negative debate outcome email"

        it "includes the debate outcome overview" do
          expect(mail).to have_body_text(%r[Discussion of the 2015 Christmas Adjournment])
        end
      end
    end

    context "when the signature is not the creator" do
      let(:signature) { FactoryBot.create(:validated_signature, petition: petition, name: "Laura Palmer", email: "laura@red-room.example.com") }
      subject(:mail) { described_class.notify_signer_of_negative_debate_outcome(petition, signature) }

      shared_examples_for "a debate outcome email" do
        it "addresses the signatory by name" do
          expect(mail).to have_body_text("Dear Laura Palmer,")
        end

        it "sends it only to the signatory" do
          expect(mail.to).to eq(%w[laura@red-room.example.com])
          expect(mail.cc).to be_blank
          expect(mail.bcc).to be_blank
        end

        it "includes a link to the petition page" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}])
        end

        it "includes the petition action" do
          expect(mail).to have_body_text(%r[Allow organic vegetable vans to use red diesel])
        end

        it "includes an unsubscribe link" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe\?token=#{signature.unsubscribe_token}])
        end

        it "has a List-Unsubscribe header" do
          expect(mail).to have_header("List-Unsubscribe", "<https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe?token=#{signature.unsubscribe_token}>")
        end

        it "has a List-Unsubscribe-Post header" do
          expect(mail).to have_header("List-Unsubscribe-Post", "List-Unsubscribe=One-Click")
        end
      end

      shared_examples_for "a negative debate outcome email" do
        it "has the correct subject" do
          expect(mail).to have_subject("Parliament didn’t debate “Allow organic vegetable vans to use red diesel”")
        end

        it "has the negative message in the body" do
          expect(mail).to have_body_text("The Petitions Committee decided not to debate the petition you signed")
        end
      end

      context "when the debate outcome is not filled out" do
        before do
          FactoryBot.create(:debate_outcome, petition: petition)
        end

        it_behaves_like "a debate outcome email"
        it_behaves_like "a negative debate outcome email"
      end

      context "when the debate outcome is filled out" do
        before do
          FactoryBot.create(:debate_outcome,
            debated_on: "2015-09-24",
            overview: "Discussion of the 2015 Christmas Adjournment",
            transcript_url: "http://www.publications.parliament.uk/pa/cm201509/cmhansrd/cm20150924/debtext/20150924-0003.htm#2015092449#000001",
            video_url: "http://parliamentlive.tv/event/index/20150924000001",
            debate_pack_url: "http://researchbriefings.parliament.uk/ResearchBriefing/Summary/CDP-2015-0001",
            public_engagement_url: "https://committees.parliament.uk/public-engagement",
            debate_summary_url: "https://ukparliament.shorthandstories.com/about-a-petition",
            petition: petition,
          )
        end

        it_behaves_like "a debate outcome email"
        it_behaves_like "a negative debate outcome email"

        it "includes the debate outcome overview" do
          expect(mail).to have_body_text(%r[Discussion of the 2015 Christmas Adjournment])
        end
      end
    end
  end

  describe "notifying signature of a positive debate outcome" do
    let(:petition) { FactoryBot.create(:open_petition, attributes) }

    context "when the signature is the creator" do
      let(:signature) { petition.creator }
      subject(:mail) { described_class.notify_creator_of_positive_debate_outcome(petition, signature) }

      shared_examples_for "a debate outcome email" do
        it "addresses the signatory by name" do
          expect(mail).to have_body_text("Dear Barry Butler,")
        end

        it "sends it only to the creator" do
          expect(mail.to).to eq(%w[bazbutler@gmail.com])
          expect(mail.cc).to be_blank
          expect(mail.bcc).to be_blank
        end

        it "includes a link to the petition page" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}])
        end

        it "includes the petition action" do
          expect(mail).to have_body_text(%r[Allow organic vegetable vans to use red diesel])
        end

        it "includes an unsubscribe link" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe\?token=#{signature.unsubscribe_token}])
        end

        it "has a List-Unsubscribe header" do
          expect(mail).to have_header("List-Unsubscribe", "<https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe?token=#{signature.unsubscribe_token}>")
        end

        it "has a List-Unsubscribe-Post header" do
          expect(mail).to have_header("List-Unsubscribe-Post", "List-Unsubscribe=One-Click")
        end
      end

      shared_examples_for "a positive debate outcome email" do
        it "has the correct subject" do
          expect(mail).to have_subject("Parliament debated “Allow organic vegetable vans to use red diesel”")
        end

        it "has the positive message in the body" do
          expect(mail).to have_body_text("Parliament debated your petition")
        end
      end

      context "when the debate outcome is not filled out" do
        before do
          FactoryBot.create(:debate_outcome, petition: petition)
        end

        it_behaves_like "a debate outcome email"
        it_behaves_like "a positive debate outcome email"
      end

      context "when the debate outcome is filled out" do
        before do
          FactoryBot.create(:debate_outcome,
            debated_on: "2015-09-24",
            overview: "Discussion of the 2015 Christmas Adjournment",
            transcript_url: "http://www.publications.parliament.uk/pa/cm201509/cmhansrd/cm20150924/debtext/20150924-0003.htm#2015092449#000001",
            video_url: "http://parliamentlive.tv/event/index/20150924000001",
            debate_pack_url: "http://researchbriefings.parliament.uk/ResearchBriefing/Summary/CDP-2015-0001",
            public_engagement_url: "https://committees.parliament.uk/public-engagement",
            debate_summary_url: "https://ukparliament.shorthandstories.com/about-a-petition",
            petition: petition,
          )
        end

        it_behaves_like "a debate outcome email"
        it_behaves_like "a positive debate outcome email"

        it "includes the debate outcome overview" do
          expect(mail).to have_body_text(%r[Discussion of the 2015 Christmas Adjournment])
        end

        it "includes a link to the transcript of the debate" do
          expect(mail).to have_body_text(%r[http://www.publications.parliament.uk/pa/cm201509/cmhansrd/cm20150924/debtext/20150924-0003.htm#2015092449#000001])
        end

        it "includes a link to the video of the debate" do
          expect(mail).to have_body_text(%r[http://parliamentlive.tv/event/index/20150924000001])
        end
      end
    end

    context "when the signature is not the creator" do
      let(:signature) { FactoryBot.create(:validated_signature, petition: petition, name: "Laura Palmer", email: "laura@red-room.example.com") }
      subject(:mail) { described_class.notify_signer_of_positive_debate_outcome(petition, signature) }

      shared_examples_for "a debate outcome email" do
        it "addresses the signatory by name" do
          expect(mail).to have_body_text("Dear Laura Palmer,")
        end

        it "sends it only to the signatory" do
          expect(mail.to).to eq(%w[laura@red-room.example.com])
          expect(mail.cc).to be_blank
          expect(mail.bcc).to be_blank
        end

        it "includes a link to the petition page" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}])
        end

        it "includes the petition action" do
          expect(mail).to have_body_text(%r[Allow organic vegetable vans to use red diesel])
        end

        it "includes an unsubscribe link" do
          expect(mail).to have_body_text(%r[https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe\?token=#{signature.unsubscribe_token}])
        end

        it "has a List-Unsubscribe header" do
          expect(mail).to have_header("List-Unsubscribe", "<https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe?token=#{signature.unsubscribe_token}>")
        end

        it "has a List-Unsubscribe-Post header" do
          expect(mail).to have_header("List-Unsubscribe-Post", "List-Unsubscribe=One-Click")
        end
      end

      shared_examples_for "a positive debate outcome email" do
        it "has the correct subject" do
          expect(mail).to have_subject("Parliament debated “Allow organic vegetable vans to use red diesel”")
        end

        it "has the positive message in the body" do
          expect(mail).to have_body_text("Parliament debated the petition you signed")
        end
      end

      context "when the debate outcome is not filled out" do
        before do
          FactoryBot.create(:debate_outcome, petition: petition)
        end

        it_behaves_like "a debate outcome email"
        it_behaves_like "a positive debate outcome email"
      end

      context "when the debate outcome is filled out" do
        before do
          FactoryBot.create(:debate_outcome,
            debated_on: "2015-09-24",
            overview: "Discussion of the 2015 Christmas Adjournment",
            transcript_url: "http://www.publications.parliament.uk/pa/cm201509/cmhansrd/cm20150924/debtext/20150924-0003.htm#2015092449#000001",
            video_url: "http://parliamentlive.tv/event/index/20150924000001",
            debate_pack_url: "http://researchbriefings.parliament.uk/ResearchBriefing/Summary/CDP-2015-0001",
            public_engagement_url: "https://committees.parliament.uk/public-engagement",
            debate_summary_url: "https://ukparliament.shorthandstories.com/about-a-petition",
            petition: petition,
          )
        end

        it_behaves_like "a debate outcome email"
        it_behaves_like "a positive debate outcome email"

        it "includes the debate outcome overview" do
          expect(mail).to have_body_text(%r[Discussion of the 2015 Christmas Adjournment])
        end

        it "includes a link to the transcript of the debate" do
          expect(mail).to have_body_text(%r[http://www.publications.parliament.uk/pa/cm201509/cmhansrd/cm20150924/debtext/20150924-0003.htm#2015092449#000001])
        end

        it "includes a link to the video of the debate" do
          expect(mail).to have_body_text(%r[http://parliamentlive.tv/event/index/20150924000001])
        end
      end
    end
  end

  describe "notifying signature of a revised or corrected Government response" do
    let :petition do
      FactoryBot.create(:responded_petition,
        action: "Allow organic vegetable vans to use red diesel",
        response_summary: "Sounds like a good idea",
        response_details: "We’ll get right on that"
      )
    end

    let(:creator) do
      petition.creator.tap { |c| c.update!(name: "Barry Butler", email: "bazbutler@gmail.com") }
    end

    let(:signer) do
      FactoryBot.create(:validated_signature,
        name: "Laura Palmer",
        email: "laurapalmer@hotmail.com",
        petition: petition
      )
    end

    let(:government_response) do
      FactoryBot.create(:government_response,
        petition: petition,
        response_type: response_type,
        summary: "Actually it sounds like a bad idea",
        details: "We won’t be doing that",
        responded_on: petition.government_response.responded_on + 1
      )
    end

    %w[revised corrected].each do |type|
      context "when the response is #{type}" do
        let(:response_type) { type }

        {
          "creator" => [:notify_creator_of_updated_threshold_response, :creator, "Barry Butler", "bazbutler@gmail.com"],
          "signer" => [:notify_signer_of_updated_threshold_response, :signer, "Laura Palmer", "laurapalmer@hotmail.com"]
        }.each do |recipient, (method, signature_name, name, email)|
          context "and the signature is the #{recipient}" do
            let(:signature) { public_send(signature_name) }
            subject(:mail) { described_class.public_send(method, petition, signature, government_response) }

            it "is sent to the right address" do
              expect(mail.to).to eq([email])
            end

            it "has the correct subject" do
              expect(mail).to have_subject("Government has issued a #{type} response to “Allow organic vegetable vans to use red diesel”")
            end

            it "addresses the signatory by name" do
              expect(mail).to have_body_text("Dear #{name},")
            end

            it "includes a link to the petition page" do
              expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}])
            end

            it "explains that the response has been #{type}" do
              expect(mail).to have_body_text("has received a #{type} response from the Government to this petition")
              expect(mail).to have_body_text("This #{type} response has now been uploaded to the petitions website")
            end

            it "includes a link to read the response online" do
              expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}\?reveal_response=yes#response])
            end

            it "doesn't include the response itself" do
              expect(mail).not_to have_body_text("Actually it sounds like a bad idea")
              expect(mail).not_to have_body_text("We won’t be doing that")
            end

            it "has a List-Unsubscribe header" do
              expect(mail).to have_header("List-Unsubscribe", %r[/signatures/#{signature.id}/unsubscribe\?token=#{signature.unsubscribe_token}])
            end
          end
        end
      end
    end
  end

  describe "notifying signature of debate scheduled" do
    let(:petition) { FactoryBot.create(:open_petition, :scheduled_for_debate, attributes) }

    shared_examples_for "a debate scheduled email" do
      it "addresses the signatory by name" do
        expect(mail).to have_body_text("Dear #{signature.name},")
      end

      it "sends it only to the signatory" do
        expect(mail.to).to eq([signature.email])
        expect(mail.cc).to be_blank
        expect(mail.bcc).to be_blank
      end

      it "includes a link to the petition page" do
        expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}])
      end

      it "includes an unsubscribe link" do
        expect(mail).to have_body_text(%r[https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe\?token=#{signature.unsubscribe_token}])
      end

      it "has a List-Unsubscribe header" do
        expect(mail).to have_header("List-Unsubscribe", "<https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe?token=#{signature.unsubscribe_token}>")
      end

      it "has a List-Unsubscribe-Post header" do
        expect(mail).to have_header("List-Unsubscribe-Post", "List-Unsubscribe=One-Click")
      end
    end

    context "when the signature is the creator" do
      let(:signature) { petition.creator }
      subject(:mail) { described_class.notify_creator_of_debate_scheduled(petition, signature) }

      it_behaves_like "a debate scheduled email"

      it "has the correct subject" do
        expect(mail).to have_subject("Parliament will debate “Allow organic vegetable vans to use red diesel”")
      end

      it "identifies them as the creator" do
        expect(mail).to have_body_text(%[Parliament is going to debate your petition])
      end
    end

    context "when the signature is not the creator" do
      let(:signature) { FactoryBot.create(:validated_signature, petition: petition, name: "Laura Palmer", email: "laura@red-room.example.com") }
      subject(:mail) { described_class.notify_signer_of_debate_scheduled(petition, signature) }

      it_behaves_like "a debate scheduled email"

      it "has the correct subject" do
        expect(mail).to have_subject("Parliament will debate “Allow organic vegetable vans to use red diesel”")
      end

      it "identifies them as a ordinary signature" do
        expect(mail).to have_body_text(%[Parliament is going to debate the petition you signed])
      end
    end
  end

  describe "emailing a signature" do
    let(:petition) { FactoryBot.create(:open_petition, :scheduled_for_debate, attributes) }
    let(:email) { FactoryBot.create(:petition_email, petition: petition, subject: "This is a message from the committee", body: "Message body from the petition committee") }

    shared_examples_for "a petition email" do
      it "has the correct subject" do
        expect(mail).to have_subject("This is a message from the committee")
      end

      it "addresses the signatory by name" do
        expect(mail).to have_body_text("Dear #{signature.name},")
      end

      it "sends it only to the signatory" do
        expect(mail.to).to eq([signature.email])
        expect(mail.cc).to be_blank
        expect(mail.bcc).to be_blank
      end

      it "includes a link to the petition page" do
        expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}])
      end

      it "includes an unsubscribe link" do
        expect(mail).to have_body_text(%r[https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe\?token=#{signature.unsubscribe_token}])
      end

      it "has a List-Unsubscribe header" do
        expect(mail).to have_header("List-Unsubscribe", "<https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe?token=#{signature.unsubscribe_token}>")
      end

      it "has a List-Unsubscribe-Post header" do
        expect(mail).to have_header("List-Unsubscribe-Post", "List-Unsubscribe=One-Click")
      end

      it "includes the message body" do
        expect(mail).to have_body_text(%r[Message body from the petition committee])
      end
    end

    context "when the signature is the creator" do
      let(:signature) { petition.creator }
      subject(:mail) { described_class.email_creator(petition, signature, email) }

      it_behaves_like "a petition email"

      it "identifies them as the creator" do
        expect(mail).to have_body_text(%[You recently created the petition])
      end
    end

    context "when the signature is not the creator" do
      let(:signature) { FactoryBot.create(:validated_signature, petition: petition, name: "Laura Palmer", email: "laura@red-room.example.com") }
      subject(:mail) { described_class.email_signer(petition, signature, email) }

      it_behaves_like "a petition email"

      it "identifies them as a ordinary signature" do
        expect(mail).to have_body_text(%[You recently signed the petition])
      end
    end
  end

  describe "sending a mailshot" do
    let(:petition) { FactoryBot.create(:open_petition, :scheduled_for_debate, attributes) }
    let(:mailshot) { FactoryBot.create(:petition_mailshot, petition: petition, subject: "This is a message from the committee", body: "Message body from the petition committee") }

    shared_examples_for "a petition mailshot" do
      it "has the correct subject" do
        expect(mail).to have_subject("This is a message from the committee")
      end

      it "addresses the signatory by name" do
        expect(mail).to have_body_text("Dear #{signature.name},")
      end

      it "sends it only to the signatory" do
        expect(mail.to).to eq([signature.email])
        expect(mail.cc).to be_blank
        expect(mail.bcc).to be_blank
      end

      it "includes a link to the petition page" do
        expect(mail).to have_body_text(%r[https://petition.parliament.uk/petitions/#{petition.id}])
      end

      it "includes an unsubscribe link" do
        expect(mail).to have_body_text(%r[https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe\?token=#{signature.unsubscribe_token}])
      end

      it "has a List-Unsubscribe header" do
        expect(mail).to have_header("List-Unsubscribe", "<https://petition.parliament.uk/signatures/#{signature.id}/unsubscribe?token=#{signature.unsubscribe_token}>")
      end

      it "has a List-Unsubscribe-Post header" do
        expect(mail).to have_header("List-Unsubscribe-Post", "List-Unsubscribe=One-Click")
      end

      it "includes the message body" do
        expect(mail).to have_body_text(%r[Message body from the petition committee])
      end
    end

    context "when the signature is the creator" do
      let(:signature) { petition.creator }
      subject(:mail) { described_class.mailshot_for_creator(petition, signature, mailshot) }

      it_behaves_like "a petition mailshot"

      it "identifies them as the creator" do
        expect(mail).to have_body_text(%[You recently created the petition])
      end
    end

    context "when the signature is not the creator" do
      let(:signature) { FactoryBot.create(:validated_signature, petition: petition, name: "Laura Palmer", email: "laura@red-room.example.com") }
      subject(:mail) { described_class.mailshot_for_signer(petition, signature, mailshot) }

      it_behaves_like "a petition mailshot"

      it "identifies them as a ordinary signature" do
        expect(mail).to have_body_text(%[You recently signed the petition])
      end
    end
  end

  describe "skipping anonymized signatures" do
    let(:petition) { FactoryBot.create(:closed_petition, attributes) }
    let(:email) { FactoryBot.create(:petition_email, petition: petition, subject: "This is a message from the committee", body: "Message body from the petition committee") }
    subject(:mail) { described_class.email_signer(petition, signature, email) }

    context "when the signature is not anonymized" do
      let(:signature) { FactoryBot.create(:validated_signature, petition: petition) }

      it "will deliver the email" do
        expect(mail.perform_deliveries).to eq(true)
      end
    end

    context "when the signature is anonymized" do
      let(:signature) { FactoryBot.create(:validated_signature, petition: petition, created_at: 13.months.ago, anonymized_at: 1.month.ago) }

      it "will not deliver the email" do
        expect(mail.perform_deliveries).to eq(false)
      end
    end
  end

  describe ".privacy_policy_update_email" do
    let(:privacy_notification) do
      FactoryBot.create(
        :privacy_notification,
        id:  "6613a3fd-c2c4-5bc2-a6de-3dc0b2527dd6",
        ignore_petitions_before: 1.year.ago
      )
    end

    let!(:petitions) do
      6.times.map do |n|
        petition = FactoryBot.create(:open_petition, created_at: n.days.ago)

        petition.tap do |petition|
          FactoryBot.create(
            :validated_signature,
            name: "Alice",
            email: "alice@example.com",
            petition: petition
          )
        end
      end
    end

    let(:mail) do
      described_class.privacy_policy_update_email(privacy_notification)
    end

    let(:mail_body) { mail.body.encoded }

    it "sets to" do
      expect(mail.to).to contain_exactly("alice@example.com")
    end

    it "sets subject" do
      expect(mail.subject).to eq(
        I18n.t("petitions.emails.subjects.privacy_policy_update_email")
      )
    end

    it "sets body" do
      expect(mail_body).to include("Dear Alice")
    end

    it "includes first 5 petitions" do
      petitions.first(5).each do |petition|
        expect(mail_body).to include(petition.action)
      end

      expect(mail_body).not_to include(petitions.last.action)
    end

    it "includes remaining petition count" do
      expect(mail_body).to include("1 petition")
    end
  end
end
