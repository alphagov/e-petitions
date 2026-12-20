require 'rails_helper'

RSpec.describe StripForwardedHost do
  let(:app) { ->(env) { [200, {}, [env]] } }
  let(:middleware) { described_class.new(app) }

  it "removes the X-Forwarded-Host and Forwarded headers" do
    env = Rack::MockRequest.env_for(
      "https://petition.parliament.uk/",
      "HTTP_X_FORWARDED_HOST" => "moderate.petition.parliament.uk",
      "HTTP_FORWARDED" => "host=moderate.petition.parliament.uk",
      "HTTP_X_FORWARDED_PROTO" => "https"
    )

    _, _, body = middleware.call(env)

    expect(body.first).not_to include("HTTP_X_FORWARDED_HOST", "HTTP_FORWARDED")
    expect(body.first).to include("HTTP_X_FORWARDED_PROTO" => "https")
  end

  it "is the first middleware in the stack" do
    expect(Rails.application.middleware.first).to eq(described_class)
  end
end
