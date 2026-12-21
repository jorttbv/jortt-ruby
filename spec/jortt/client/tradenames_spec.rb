# frozen_string_literal: true

require 'spec_helper'

describe Jortt::Client::Tradenames, :vcr do
  let(:client) { jortt_client }

  describe '#index' do
    subject { client.tradenames.index }

    # The API cannot create a trade name, so the recorded administration needs one of its own.
    it 'returns the tradenames' do
      expect(subject).not_to be_empty
      expect(subject).to all(include('id' => a_string_matching(UUID), 'company_name' => a_kind_of(String)))
    end
  end
end
