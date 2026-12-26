require 'rails_helper'

RSpec.describe 'Requests containing invalid characters are rejected', type: :request, show_exceptions: true do
  it 'returns 400 for a parameter containing a null byte' do
    get "/petitions", params: { q: "bad\u0000request" }
    expect(response.status).to eq 400
  end

  it 'returns 400 for a parameter containing a null byte in an array' do
    get "/petitions", params: { q: ["bad\u0000request"] }
    expect(response.status).to eq 400
  end

  it 'returns 400 for a parameter containing a null byte in a hash' do
    get "/petitions", params: { q: { key: "bad\u0000request" } }
    expect(response.status).to eq 400
  end

  it 'returns 400 for a query parameter sent as an array' do
    get "/petitions.json", params: { state: "all", q: ["a", "b"] }
    expect(response.status).to eq 400
  end

  it 'returns 400 for a query parameter sent as a hash' do
    get "/petitions.json", params: { q: { a: "b" } }
    expect(response.status).to eq 400
  end

  it 'returns 400 for an archived query parameter sent as an array' do
    get "/archived/petitions.json", params: { state: "all", q: ["a", "b"] }
    expect(response.status).to eq 400
  end

  it 'returns 400 for an archived query parameter sent as a hash' do
    get "/archived/petitions.json", params: { q: { a: "b" } }
    expect(response.status).to eq 400
  end

  it 'returns 404 for an admin route spoofing the moderation host with X-Forwarded-Host' do
    get "/admin/status.json", headers: { "X-Forwarded-Host" => "moderate.petition.parliament.uk" }
    expect(response.status).to eq 404
  end

  it 'returns 404 for an admin route spoofing the moderation host with Forwarded' do
    get "/admin/status.json", headers: { "Forwarded" => "host=moderate.petition.parliament.uk" }
    expect(response.status).to eq 404
  end

  context "when the site is protected" do
    before do
      Site.instance.update!(protected: true, username: "username", password: "password")
    end

    it 'returns 400 for login form parameters sent as a string' do
      get "/login", params: { login_form: "abc" }
      expect(response.status).to eq 400
    end

    it 'returns 400 for login form parameters sent as an array' do
      post "/login", params: { login_form: ["abc"] }
      expect(response.status).to eq 400
    end

    it 'returns 200 for the login page without form parameters' do
      get "/login"
      expect(response.status).to eq 200
    end
  end

  it 'returns 400 for feedback form parameters sent as a string' do
    post "/feedback", params: { feedback: "abc" }
    expect(response.status).to eq 400
  end

  it 'returns 400 for feedback form parameters sent as an array' do
    post "/feedback", params: { feedback: ["abc"] }
    expect(response.status).to eq 400
  end

  it 'returns 400 for petition form parameters sent as a string' do
    post "/petitions/new", params: { petition_creator: "abc" }
    expect(response.status).to eq 400
  end

  it 'returns 400 for petition form parameters sent as an array' do
    post "/petitions/new", params: { petition_creator: ["abc"] }
    expect(response.status).to eq 400
  end

  context "when signing a petition" do
    let!(:petition) { FactoryBot.create(:open_petition) }

    it 'returns 400 for signature form parameters sent as a string' do
      post "/petitions/#{petition.id}/signatures/new", params: { signature: "abc" }
      expect(response.status).to eq 400
    end

    it 'returns 400 for signature form parameters sent as an array' do
      post "/petitions/#{petition.id}/signatures/new", params: { signature: ["abc"] }
      expect(response.status).to eq 400
    end
  end

  it 'returns 404 for the removed admin profile route' do
    host! "moderate.petition.parliament.uk"
    https!

    get "/admin/profile/1/edit"
    expect(response.status).to eq 404
  end

  it 'returns 400 for a malformed multipart/form-data request' do
    post "/petitions", params: "--12345", headers: { 'Content-Type' => 'multipart/form-data; boundary=12345' }
    expect(response.status).to eq 400
  end

  context "when logged in as an admin", csrf: false do
    let(:user_attributes) do
      {
        first_name: "System",
        last_name: "Administrator",
        email: "admin@example.com"
      }
    end

    let(:login_params) do
      { email: "admin@example.com" }
    end

    before do
      host! "moderate.petition.parliament.uk"
      https!

      sso_user = FactoryBot.create(:sysadmin_sso_user, **user_attributes)
      OmniAuth.config.mock_auth[:example] = sso_user

      post "/admin/login", params: { user: login_params }

      expect(response.status).to eq(307)
      expect(response.location).to eq("https://moderate.petition.parliament.uk/admin/auth/example")

      follow_redirect!(params: request.POST)

      expect(response.status).to eq(302)
      expect(response.location).to eq("https://moderate.petition.parliament.uk/admin/auth/example/callback")

      follow_redirect!

      expect(response.status).to eq(200)
      expect(response).to have_header("Refresh", "0; url=https://moderate.petition.parliament.uk/admin")
    end

    context "and uploading a debate outcome image" do
      let!(:petition) { FactoryBot.create(:debated_petition) }
      let!(:image) { fixture_file_upload('debate_outcome/blank_image-2x.jpg') }

      it 'does not return 400 for an image containing null bytes' do
        patch "/admin/petitions/#{petition.id}/debate-outcome", params: { debate_outcome: { image: image } }

        expect(response.status).to eq(302)
        expect(response.location).to eq("https://moderate.petition.parliament.uk/admin/petitions/#{petition.id}")
      end
    end
  end

  context "when attempting to login as an admin", csrf: false do
    before do
      host! "moderate.petition.parliament.uk"
      https!
    end

    context "on an unknown provider" do
      let(:provider) { "/admin/auth/unknown" }

      it "redirects to the login page on the passthru url" do
        get "#{provider}"

        expect(response.status).to eq(302)
        expect(response.location).to eq("https://moderate.petition.parliament.uk/admin/login")
        expect(flash[:alert]).to eq("Invalid login details")
      end

      it "redirects to the login page on the callback url" do
        get "#{provider}/callback"

        expect(response.status).to eq(302)
        expect(response.location).to eq("https://moderate.petition.parliament.uk/admin/login")
        expect(flash[:alert]).to eq("Invalid login details")
      end
    end

    context "on a known provider" do
      let(:provider) { "/admin/auth/example" }

      it "redirects to the login page on the passthru url" do
        get "#{provider}"

        expect(response.status).to eq(302)
        expect(response.location).to eq("https://moderate.petition.parliament.uk/admin/login")
        expect(flash[:alert]).to eq("Invalid login details")
      end

      it "redirects to the login page on the callback url" do
        get "#{provider}/callback"

        expect(response.status).to eq(302)
        expect(response.location).to eq("https://moderate.petition.parliament.uk/admin/login")
        expect(flash[:alert]).to eq("Invalid login details")
      end

      context "with OmniAuth test mode disabled" do
        before do
          OmniAuth.config.test_mode = false
        end

        it "returns 404 for a single logout request without a SAML payload" do
          get "#{provider}/slo"
          expect(response.status).to eq(404)
        end

        it "returns 404 for a service provider initiated single logout request" do
          get "#{provider}/spslo"
          expect(response.status).to eq(404)
        end
      end

      context "with invalid auth data" do
        let(:user_attributes) do
          { first_name: "", last_name: "", email: "" }
        end

        let(:login_params) do
          { email: "admin@example.com" }
        end

        it "redirects to the login page" do
          sso_user = FactoryBot.create(:sso_user, **user_attributes)
          OmniAuth.config.mock_auth[:example] = sso_user

          post "/admin/login", params: { user: login_params }

          expect(response.status).to eq(307)
          expect(response.location).to eq("https://moderate.petition.parliament.uk/admin/auth/example")

          follow_redirect!(params: request.POST)

          expect(response.status).to eq(302)
          expect(response.location).to eq("https://moderate.petition.parliament.uk/admin/auth/example/callback")

          follow_redirect!

          expect(response.status).to eq(302)
          expect(response.location).to eq("https://moderate.petition.parliament.uk/admin/login")
          expect(flash[:alert]).to eq("Invalid login details")
        end
      end
    end
  end
end
