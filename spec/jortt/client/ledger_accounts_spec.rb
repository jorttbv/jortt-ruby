# frozen_string_literal: true

require 'spec_helper'

describe Jortt::Client::LedgerAccounts, :vcr do
  let(:client) { jortt_client }

  describe '#index' do
    subject { client.ledger_accounts.index }

    # Every administration has its own ledger account ids, so assert the shape.
    it 'returns the ledger accounts' do
      expect(subject).not_to be_empty
      expect(subject).to all(
        include(
          'ledger_account_id' => a_string_matching(UUID),
          'name' => a_kind_of(String),
          'parent_ledger_account_id' => a_string_matching(UUID).or(be_nil),
          'selectable' => be(true).or(be(false)),
        ),
      )
    end
  end

  describe '#default_id' do
    subject { client.ledger_accounts.default_id }

    it 'returns the ledger account a line item is booked on by default' do
      expect(client.ledger_accounts.index.map { |account| account['ledger_account_id'] }).to include(subject)
    end
  end
end
