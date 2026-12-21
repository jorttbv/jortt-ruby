# frozen_string_literal: true

require 'spec_helper'

describe Jortt::Client::Organizations, :vcr do
  let(:client) { jortt_client }

  describe '#me' do
    subject { client.organizations.me }

    # Any administration records this spec, so assert the shape rather than its name.
    it 'returns the logged in organization' do
      expect(subject).to include('id' => a_string_matching(UUID), 'company_name' => a_kind_of(String))
    end
  end
end
