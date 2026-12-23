require 'rails_helper'

RSpec.describe CloudFrontRemoteIp do
  let(:proxies) { ActionDispatch::RemoteIp::TRUSTED_PROXIES }
  let(:x_forwarded_for) { "2600:1900:0:2100::1101, 15.158.204.239, 10.0.1.203" }
  let(:headers) { { "REMOTE_ADDR" => "10.0.1.203", "HTTP_X_FORWARDED_FOR" => x_forwarded_for } }
  let(:env) { Rack::MockRequest.env_for("https://petition.parliament.uk/", headers) }
  let(:request) { ActionDispatch::Request.new(env) }

  subject(:remote_ip) do
    described_class::CloudFrontGetIp.new(request, true, proxies).to_s
  end

  context "when the request is from CloudFront" do
    before do
      headers["HTTP_X_AMZ_CF_ID"] = "abc123"
    end

    it "removes the CloudFront edge ip address" do
      expect(remote_ip).to eq("2600:1900:0:2100::1101")
    end

    context "and there is a Forwarded header with only a trusted proxy address" do
      before do
        headers["HTTP_FORWARDED"] = "for=127.0.0.1"
      end

      it "raises an IpSpoofAttackError rather than a NoMethodError" do
        expect { remote_ip }.to raise_error(ActionDispatch::RemoteIp::IpSpoofAttackError)
      end
    end

    context "and there is a Forwarded header with no valid address" do
      before do
        headers["HTTP_FORWARDED"] = "for=unknown"
      end

      it "raises an IpSpoofAttackError rather than a NoMethodError" do
        expect { remote_ip }.to raise_error(ActionDispatch::RemoteIp::IpSpoofAttackError)
      end
    end
  end

  context "when the request is not from CloudFront" do
    it "returns the last untrusted ip address" do
      expect(remote_ip).to eq("15.158.204.239")
    end
  end
end
