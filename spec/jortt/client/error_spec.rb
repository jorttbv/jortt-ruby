# frozen_string_literal: true

require 'spec_helper'

describe Jortt::Client::Error, :vcr do
  let(:client) { jortt_client }

  it 'raises Jortt::Client::JorttError' do
    expect do
      client.customers.show(999)
    end.to raise_error do |error|
      expect(error).to be_a(Jortt::Client::Error)
      expect(error).to be_an_instance_of(Jortt::Client::JorttError)
      expect(error).to have_attributes(code: 422, key: 'params.invalid')
      expect(error.details).to include(a_hash_including('key' => 'is_invalid'))
    end
  end

  context 'without a recorded API', vcr: false do
    before do
      VCR.turn_off!

      stub_request(:any, "#{jortt_oauth_provider_url}/token")
        .to_return(
          headers: {content_type: 'application/json'},
          body: {access_token: 'abc'}.to_json,
        )
    end

    after { VCR.turn_on! }

    let(:id) { '1aa9cd93-aa14-4184-ba01-1fa2776d2e2d' }

    context '502 Bad Gateway' do
      let(:body) do
        <<~BODY
          <html>
          <head><title>502 Bad Gateway</title></head>
          <body>
          <center><h1>502 Bad Gateway</h1></center>
          </body>
          </html>
        BODY
      end

      before do
        stub_request(:get, "#{jortt_site_url}/v5/customers/#{id}")
          .to_return(status: [502, 'Bad Gateway'], headers: {content_type: 'text/html'}, body: body)
      end

      it 'raises ServerError' do
        expect do
          client.customers.show(id)
        end.to raise_error do |error|
          expect(error).to be_a(Jortt::Client::Error)
          expect(error).to be_an_instance_of(Jortt::Client::ServerError)
          expect(error).to have_attributes(status: 502, message: 'Bad Gateway', body: body)
        end
      end
    end

    context 'a bare message string under error' do
      before do
        stub_request(:get, "#{jortt_site_url}/v5/customers/#{id}")
          .to_return(
            status: 401,
            headers: {content_type: 'application/json'},
            body: {error: 'invalid_token'}.to_json,
          )
      end

      it 'raises JorttError with the message' do
        expect do
          client.customers.show(id)
        end.to raise_error do |error|
          expect(error).to be_an_instance_of(Jortt::Client::JorttError)
          expect(error).to have_attributes(code: 401, key: nil, message: 'invalid_token', details: [])
        end
      end
    end
  end
end
