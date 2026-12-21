# frozen_string_literal: true

require_relative 'base'

module Jortt # :nodoc:
  class Client # :nodoc:
    ##
    # Exposes the ledger accounts invoice line items can be booked on.
    #
    # @see { Jortt::Client.ledger_accounts }
    class LedgerAccounts < Base
      ##
      # Returns the list of Ledger Accounts that can be used to categorize Line Items on an Invoice
      # for in your Profit and Loss report using the GET /v5/invoices/ledger_accounts endpoint.
      # https://developer.jortt.nl/#listinvoiceledgeraccounts
      #
      # Only the accounts marked +selectable+ can be put on a line item.
      #
      # @example
      #   client.ledger_accounts.index
      #
      def index
        client.get(make_path('/v5/invoices/ledger_accounts')).fetch('ledger_accounts')
      end

      ##
      # Returns the identifier of the Ledger Account a line item without one is booked on,
      # from the GET /v5/invoices/ledger_accounts endpoint.
      # https://developer.jortt.nl/#listinvoiceledgeraccounts
      #
      # @example
      #   client.ledger_accounts.default_id
      #
      def default_id
        client.get(make_path('/v5/invoices/ledger_accounts')).fetch('default_ledger_account_id')
      end
    end
  end
end
