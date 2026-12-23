require 'rails_helper'

RSpec.describe LoginController, type: :controller do
  before do
    request.env["REMOTE_ADDR"] = "0.0.0.0"
  end

  context "when the site is not protected" do
    before do
      Site.instance.update!(protected: false)
    end

    describe "GET /login" do
      it "redirects to the home page" do
        get :new
        expect(response).to redirect_to("https://petition.parliament.uk/")
      end
    end

    describe "POST /login" do
      it "redirects to the home page" do
        post :create, params: { login_form: { username: "username", password: "password" } }
        expect(response).to redirect_to("https://petition.parliament.uk/")
      end

      it "doesn't set the login cookie" do
        post :create, params: { login_form: { username: "username", password: "password" } }
        expect(cookies[:login]).to be_nil
      end
    end
  end

  context "when the site is protected" do
    before do
      Site.instance.update!(protected: true, username: "username", password: "password")
    end

    describe "GET /login" do
      it "renders the login form" do
        get :new
        expect(response).to have_http_status(200)
        expect(response).to render_template("login/new")
      end

      context "and the site is disabled" do
        before do
          Site.instance.update!(enabled: false)
        end

        it "renders the login form" do
          get :new
          expect(response).to have_http_status(200)
          expect(response).to render_template("login/new")
        end
      end

      context "and the user is already logged in" do
        before do
          cookies[:login] = Site.login_digest
        end

        it "redirects to the home page" do
          get :new
          expect(response).to redirect_to("https://petition.parliament.uk/")
        end
      end
    end

    describe "POST /login" do
      context "with valid credentials" do
        before do
          post :create, params: { login_form: { username: " username ", password: "password" } }
        end

        it "sets the login cookie" do
          expect(cookies[:login]).to eq(Site.login_digest)
        end

        it "makes the login cookie HTTP only" do
          expect(response.headers["Set-Cookie"]).to match(/login=.*; httponly/i)
        end

        it "doesn't make the login cookie SameSite=Strict" do
          expect(response.headers["Set-Cookie"]).not_to match(/login=.*; samesite=strict/i)
        end

        it "redirects to the home page" do
          expect(response).to redirect_to("https://petition.parliament.uk/")
        end
      end

      context "with an invalid password" do
        before do
          post :create, params: { login_form: { username: "username", password: "wrong" } }
        end

        it "doesn't set the login cookie" do
          expect(cookies[:login]).to be_nil
        end

        it "re-renders the login form" do
          expect(response).to have_http_status(200)
          expect(response).to render_template("login/new")
        end

        it "adds an error to the username" do
          expect(assigns[:login].errors[:username]).to include("Invalid username/password combination")
        end
      end

      context "with an invalid username" do
        before do
          post :create, params: { login_form: { username: "wrong", password: "password" } }
        end

        it "doesn't set the login cookie" do
          expect(cookies[:login]).to be_nil
        end

        it "adds an error to the username" do
          expect(assigns[:login].errors[:username]).to include("Invalid username/password combination")
        end
      end

      context "with missing credentials" do
        before do
          post :create, params: { login_form: { username: "", password: "" } }
        end

        it "doesn't set the login cookie" do
          expect(cookies[:login]).to be_nil
        end

        it "adds errors to the username and password" do
          expect(assigns[:login].errors[:username]).to include("Enter a username")
          expect(assigns[:login].errors[:password]).to include("Enter a password")
        end
      end
    end

    describe "GET /logout" do
      before do
        cookies[:login] = Site.login_digest
        get :destroy
      end

      it "deletes the login cookie" do
        expect(cookies[:login]).to be_nil
      end

      it "redirects to the login page" do
        expect(response).to redirect_to("https://petition.parliament.uk/login")
      end
    end
  end
end
