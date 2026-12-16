require 'rails_helper'

RSpec.describe Admin::GovernmentResponsesController, type: :controller, admin: true do
  let!(:petition) { FactoryBot.create(:open_petition) }

  let(:petition_url) { "https://moderate.petition.parliament.uk/admin/petitions/#{petition.id}" }
  let(:new_response_url) { "#{petition_url}/government-responses/new" }

  let(:government_response_attributes) do
    {
      responded_on: Date.civil(2018, 6, 23),
      summary: 'The government agrees',
      details: 'Your petition is brilliant and we will do our utmost to make it law.'
    }
  end

  context 'not logged in' do
    it 'redirects GET /new to the login page' do
      get :new, params: { petition_id: petition.id }
      expect(response).to redirect_to('https://moderate.petition.parliament.uk/admin/login')
    end

    it 'redirects POST /create to the login page' do
      post :create, params: { petition_id: petition.id }
      expect(response).to redirect_to('https://moderate.petition.parliament.uk/admin/login')
    end

    it 'redirects GET /edit to the login page' do
      get :edit, params: { petition_id: petition.id, id: 1 }
      expect(response).to redirect_to('https://moderate.petition.parliament.uk/admin/login')
    end

    it 'redirects PATCH /update to the login page' do
      patch :update, params: { petition_id: petition.id, id: 1 }
      expect(response).to redirect_to('https://moderate.petition.parliament.uk/admin/login')
    end

    it 'redirects DELETE /destroy to the login page' do
      delete :destroy, params: { petition_id: petition.id, id: 1 }
      expect(response).to redirect_to('https://moderate.petition.parliament.uk/admin/login')
    end
  end

  context 'logged in as reviewer user' do
    let(:user) { FactoryBot.create(:reviewer_user) }
    before { login_as(user) }

    it 'redirects GET /new to the admin hub page' do
      get :new, params: { petition_id: petition.id }
      expect(response).to redirect_to('https://moderate.petition.parliament.uk/admin')
      expect(controller).to set_flash[:alert].to("You must be logged in as a moderator or system administrator to view this page")
    end

    it 'redirects POST /create to the admin hub page' do
      post :create, params: { petition_id: petition.id }
      expect(response).to redirect_to('https://moderate.petition.parliament.uk/admin')
    end

    it 'redirects DELETE /destroy to the admin hub page' do
      delete :destroy, params: { petition_id: petition.id, id: 1 }
      expect(response).to redirect_to('https://moderate.petition.parliament.uk/admin')
    end
  end

  context 'logged in as moderator user' do
    let(:user) { FactoryBot.create(:moderator_user) }
    before { login_as(user) }

    describe 'GET /new' do
      it 'fetches the requested petition' do
        get :new, params: { petition_id: petition.id }
        expect(assigns(:petition)).to eq petition
      end

      it 'builds a new Government response' do
        get :new, params: { petition_id: petition.id }
        expect(assigns(:government_response)).to be_new_record
      end

      it 'responds successfully and renders the petitions/show template' do
        get :new, params: { petition_id: petition.id }
        expect(response).to be_successful
        expect(response).to render_template('petitions/show')
      end

      %w[pending validated sponsored].each do |state|
        it "raises a 404 for a #{state} petition" do
          petition.update_column(:state, state)

          expect {
            get :new, params: { petition_id: petition.id }
          }.to raise_error(ActiveRecord::RecordNotFound)
        end
      end

      %w[rejected hidden].each do |state|
        it "responds successfully for a #{state} petition" do
          petition.update_column(:state, state)
          get :new, params: { petition_id: petition.id }
          expect(response).to be_successful
        end
      end
    end

    describe 'POST /create' do
      def do_post(overrides = {})
        login_as(user)

        params = {
          petition_id: petition.id,
          government_response: government_response_attributes
        }

        post :create, params: params.merge(overrides)
      end

      context 'when clicking the Email button' do
        def do_email(overrides = {})
          do_post({ save_and_email: "Email and publish response" }.merge(overrides))
        end

        it 'redirects to the petition page' do
          do_email
          expect(response).to redirect_to petition_url
        end

        it 'tells the moderator that their email will be sent overnight' do
          do_email
          expect(flash[:notice]).to eq 'Email will be sent overnight'
        end

        it 'stores the supplied Government response in the db' do
          do_email
          government_response = petition.reload.government_response
          expect(government_response.responded_on).to eq government_response_attributes[:responded_on]
          expect(government_response.summary).to eq government_response_attributes[:summary]
          expect(government_response.details).to eq government_response_attributes[:details]
          expect(government_response.response_type).to be_nil
        end

        it 'stamps the current time on the government_response_at timestamp in the db' do
          time = 6.days.from_now
          travel_to time do
            do_email
            expect(petition.reload.government_response_at).to be_within(1.second).of time
          end
        end

        it "sets the 'government_response' email requested receipt timestamp" do
          time = 5.days.from_now
          travel_to time do
            do_email
            expect(petition.reload.get_email_requested_at_for('government_response')).to be_within(1.second).of time
          end
        end

        it 'queues a job to process the emails' do
          assert_enqueued_jobs 1 do
            do_email
          end
        end

        it 'queues the job with the new response' do
          do_email
          response = petition.reload.government_response
          expect(EmailThresholdResponseJob).to have_been_enqueued.with(hash_including(petition: petition, response: response))
        end

        it 'records when the emails were requested' do
          freeze_time do
            do_email
            expect(petition.reload.government_response.emails_requested_at).to eq(Time.current)
          end
        end
      end

      context 'when clicking the Save button' do
        def do_save(overrides = {})
          do_post({ save: "Publish response" }.merge(overrides))
        end

        it 'redirects to the petition page' do
          do_save
          expect(response).to redirect_to petition_url
        end

        it 'tells the moderator that the response was created' do
          do_save
          expect(flash[:notice]).to eq 'Created Government response successfully'
        end

        it 'stores the supplied Government response in the db' do
          expect {
            do_save
          }.to change {
            petition.government_responses.count
          }.from(0).to(1)
        end

        it 'does not queue a job to process the emails' do
          assert_enqueued_jobs 0 do
            do_save
          end
        end

        it 'does not record that the emails were requested' do
          do_save
          expect(petition.reload.government_response.emails_requested_at).to be_nil
        end
      end

      context 'with invalid params' do
        before do
          government_response_attributes[:summary] = ''
        end

        it 're-renders the petitions/show template' do
          do_post(save: "Publish response")
          expect(response).to be_successful
          expect(response).to render_template('petitions/show')
        end

        it 'leaves the in-memory instance with errors' do
          do_post(save: "Publish response")
          expect(assigns(:government_response).errors).not_to be_empty
        end

        it 'does not store the Government response in the db' do
          expect {
            do_post(save: "Publish response")
          }.not_to change {
            petition.government_responses.count
          }
        end

        it 'does not queue a job to process the emails' do
          assert_enqueued_jobs 0 do
            do_post(save_and_email: "Email and publish response")
          end
        end
      end

      context 'when the petition already has a Government response' do
        let!(:petition) { FactoryBot.create(:responded_petition) }
        let!(:original_response) { petition.government_response }

        it 'requires a response type' do
          expect {
            do_post(save: "Publish response")
          }.not_to change {
            petition.government_responses.count
          }

          expect(response).to render_template('petitions/show')
          expect(assigns(:government_response).errors[:response_type]).to include("Response type must be selected")
        end

        it 'adds a revised response that becomes the Government response' do
          government_response_attributes[:response_type] = "revised"
          government_response_attributes[:responded_on] = original_response.responded_on + 1

          expect {
            do_post(save: "Publish response")
          }.to change {
            petition.government_responses.count
          }.from(1).to(2)

          government_response = petition.reload.government_response
          expect(government_response).not_to eq(original_response)
          expect(government_response.response_type).to eq("revised")
          expect(government_response.summary).to eq('The government agrees')
        end

        it 'keeps the original response' do
          government_response_attributes[:response_type] = "corrected"
          do_post(save: "Publish response")
          expect(petition.government_responses.reload).to include(original_response)
        end
      end
    end

    describe 'GET /edit' do
      let!(:petition) { FactoryBot.create(:responded_petition) }
      let(:government_response) { petition.government_response }

      it 'fetches the requested Government response' do
        get :edit, params: { petition_id: petition.id, id: government_response.id }
        expect(assigns(:petition)).to eq petition
        expect(assigns(:government_response)).to eq government_response
      end

      it 'responds successfully and renders the edit template' do
        get :edit, params: { petition_id: petition.id, id: government_response.id }
        expect(response).to be_successful
        expect(response).to render_template('edit')
      end

      it "raises a 404 for another petition's Government response" do
        other_response = FactoryBot.create(:responded_petition).government_response

        expect {
          get :edit, params: { petition_id: petition.id, id: other_response.id }
        }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    describe 'PATCH /update' do
      let!(:petition) { FactoryBot.create(:responded_petition) }
      let(:government_response) { petition.government_response }

      def do_patch(overrides = {})
        params = {
          petition_id: petition.id,
          id: government_response.id,
          government_response: government_response_attributes
        }

        patch :update, params: params.merge(overrides)
      end

      context 'when clicking the Save button' do
        it 'redirects to the petition page' do
          do_patch(save: "Publish response")
          expect(response).to redirect_to petition_url
        end

        it 'tells the moderator that the response was updated' do
          do_patch(save: "Publish response")
          expect(flash[:notice]).to eq 'Updated Government response successfully'
        end

        it 'updates the Government response in the db' do
          do_patch(save: "Publish response")
          government_response.reload
          expect(government_response.summary).to eq government_response_attributes[:summary]
          expect(government_response.details).to eq government_response_attributes[:details]
        end

        it 'does not queue a job to process the emails' do
          assert_enqueued_jobs 0 do
            do_patch(save: "Publish response")
          end
        end
      end

      context 'when clicking the Email button' do
        it 'tells the moderator that their email will be sent overnight' do
          do_patch(save_and_email: "Email and publish response")
          expect(flash[:notice]).to eq 'Email will be sent overnight'
        end

        it 'queues a job to process the emails' do
          assert_enqueued_jobs 1 do
            do_patch(save_and_email: "Email and publish response")
          end
        end

        it 'queues the job with the updated response' do
          do_patch(save_and_email: "Email and publish response")
          expect(EmailThresholdResponseJob).to have_been_enqueued.with(hash_including(petition: petition, response: government_response))
        end

        it 'records when the emails were requested' do
          freeze_time do
            do_patch(save_and_email: "Email and publish response")
            expect(government_response.reload.emails_requested_at).to eq(Time.current)
          end
        end
      end

      context 'with invalid params' do
        before do
          government_response_attributes[:summary] = ''
        end

        it 're-renders the edit template' do
          do_patch(save: "Publish response")
          expect(response).to be_successful
          expect(response).to render_template('edit')
        end

        it 'does not update the Government response in the db' do
          expect {
            do_patch(save: "Publish response")
          }.not_to change {
            government_response.reload.summary
          }
        end
      end

      context 'when updating a revised response' do
        let!(:revised_response) do
          FactoryBot.create(:government_response, petition: petition, response_type: "revised", responded_on: petition.government_response.responded_on + 1)
        end

        it 'updates the response type' do
          government_response_attributes[:response_type] = "corrected"
          do_patch(id: revised_response.id, save: "Publish response")
          expect(revised_response.reload.response_type).to eq("corrected")
        end

        it 'requires a response type' do
          government_response_attributes[:response_type] = ""
          do_patch(id: revised_response.id, save: "Publish response")
          expect(response).to render_template('edit')
          expect(revised_response.reload.response_type).to eq("revised")
        end
      end
    end

    describe 'DELETE /destroy' do
      let!(:petition) { FactoryBot.create(:responded_petition) }
      let!(:government_response) { petition.government_response }

      context 'when it is the only Government response' do
        it 'redirects to the new Government response page and displays a notice' do
          expect(Appsignal).to receive(:increment_counter).with("petition.responded", -1)

          delete :destroy, params: { petition_id: petition.id, id: government_response.id }
          expect(response).to redirect_to(new_response_url)
          expect(controller).to set_flash[:notice].to("Deleted Government response successfully")
        end

        it 'deletes the Government response' do
          expect {
            delete :destroy, params: { petition_id: petition.id, id: government_response.id }
          }.to change {
            petition.government_responses.count
          }.from(1).to(0)
        end

        it "updates the email_requested_at timestamp for 'government_response'" do
          email_requested_at = 1.hour.ago
          petition.set_email_requested_at_for("government_response", to: email_requested_at)

          expect {
            delete :destroy, params: { petition_id: petition.id, id: government_response.id }
          }.to change {
            petition.reload.get_email_requested_at_for("government_response")
          }.from(be_within(1.second).of(email_requested_at)).to(be_within(1.second).of(Time.current))
        end

        it 'updates the government_response_at timestamp to be nil' do
          expect {
            delete :destroy, params: { petition_id: petition.id, id: government_response.id }
          }.to change {
            petition.reload.government_response_at
          }.from(be_present).to(be_nil)
        end
      end

      context 'when there are other Government responses' do
        let!(:revised_response) do
          FactoryBot.create(:government_response, petition: petition, response_type: "revised", responded_on: petition.government_response.responded_on + 1)
        end

        it 'deletes only the requested Government response' do
          delete :destroy, params: { petition_id: petition.id, id: revised_response.id }
          expect(petition.government_responses.reload).to eq([government_response])
        end

        it 'does not change the government_response_at timestamp' do
          expect {
            delete :destroy, params: { petition_id: petition.id, id: revised_response.id }
          }.not_to change {
            petition.reload.government_response_at
          }
        end
      end

      context 'when the Government response is not successfully deleted' do
        before do
          allow_any_instance_of(GovernmentResponse).to receive(:destroy).and_return(false)
        end

        it 'redirects to the new Government response page and displays an alert' do
          delete :destroy, params: { petition_id: petition.id, id: government_response.id }
          expect(response).to redirect_to(new_response_url)
          expect(controller).to set_flash[:alert].to("Unable to delete Government response - please contact support")
        end
      end
    end
  end
end
