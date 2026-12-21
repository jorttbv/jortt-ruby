# frozen_string_literal: true

require_relative 'base'

module Jortt # :nodoc:
  class Client # :nodoc:
    ##
    # Exposes the operations available for a collection of expenses.
    #
    # {#create}, {#update} and {#attach_receipt} need the +bookkeeping:write+ scope.
    # {Jortt::Client::DEFAULT_SCOPE} does not include this scope. First register the
    # application with Bookkeeping: write. Then request that level in place of
    # +bookkeeping:read+: Jortt only issues the level the application holds.
    #
    #   Jortt.client(id, secret, scope: 'invoicing:write bookkeeping:write')
    #
    # @see { Jortt::Client.expenses }
    # @see https://developer.jortt.nl/#tag-expenses
    class Expenses < Base
      ##
      # Returns all expenses using the GET /v5/expenses endpoint.
      # https://developer.jortt.nl/#listexpensesv5
      #
      # Returns a paginated list of Expenses for the current organization.
      #
      # Use +vat_date_from+ and +vat_date_till+ to filter by VAT date range.
      # Use +delivery_period_from+ and +delivery_period_till+ to filter by delivery period.
      # Give each of these four dates in +YYYY-MM-DD+ format.
      #
      # @example
      #   client.expenses.index(vat_date_from: '2026-01-01', vat_date_till: '2026-03-31')
      #
      # @param [String] vat_date_from Filter expenses with vat_date on or after this date
      # @param [String] vat_date_till Filter expenses with vat_date on or before this date
      # @param [String] delivery_period_from Filter expenses with delivery_period on or after this date
      # @param [String] delivery_period_till Filter expenses with delivery_period on or before this date
      # @param [String] expense_type Filter by expense type: +cost+, +income+, +balance+ or +asset+
      # @param [Boolean] has_receipt +true+ for only the expenses with a receipt, +false+ for those without
      # @param [String] query Search the description, the expense number and the total. Give 3 characters or more
      #
      def index(vat_date_from: nil, vat_date_till: nil,
                delivery_period_from: nil, delivery_period_till: nil,
                expense_type: nil, has_receipt: nil, query: nil)
        params = {
          vat_date_from: vat_date_from,
          vat_date_till: vat_date_till,
          delivery_period_from: delivery_period_from,
          delivery_period_till: delivery_period_till,
          expense_type: expense_type,
          has_receipt: has_receipt,
          query: query,
        }.compact

        client.paginated(make_path('/v5/expenses'), params)
      end

      ##
      # Returns an expense using the GET /v5/expenses/{id} endpoint.
      # https://developer.jortt.nl/#getexpensev5
      #
      # @example
      #   client.expenses.show("9afcd96e-caf8-40a1-96c9-1af16d0bc804")
      #
      def show(id)
        client.get(make_path("/v5/expenses/#{id}"))
      end

      ##
      # Creates an Expense using the POST /v5/expenses endpoint, and returns it.
      # https://developer.jortt.nl/#createexpensev5
      #
      # +expense_type+, +description+, +ledger_account_id+ and +total_amount_incl_vat+ are
      # required. +expense_type+ is one of +cost+, +income+, +balance+ or +asset+; the other
      # fields an expense needs depend on it, as listed in the API documentation. A balance
      # booking is never negative, and takes the +side+ of its ledger account, +debit+ or
      # +credit+. A cost is positive, and its +vat_line_items+ carry the +vat_amount+ only: a
      # +vat+ percentage is for income.
      #
      # @example
      #   client.expenses.create(
      #     description: 'Office equipment',
      #     ledger_account_id: '05ba2a61-a0cc-4736-9000-89fb361e85c8',
      #     expense_type: 'cost',
      #     vat_date: '2026-01-15',
      #     delivery_period: '2026-01-01',
      #     vat_type: 'btw_type_leverancier_uit_nl',
      #     total_amount_incl_vat: { value: '121.00', currency: 'EUR' },
      #     vat_line_items: [{ vat_amount: { value: '21.00', currency: 'EUR' } }]
      #   )
      #
      def create(payload)
        client.post(make_path('/v5/expenses'), payload)
      end

      ##
      # Replaces an Expense using the PUT /v5/expenses/{id} endpoint, and returns it.
      # https://developer.jortt.nl/#updateexpensev5
      #
      # Takes the same fields as {#create}, and the same fields are required, so
      # send the complete Expense rather than only the fields that changed: a field left
      # out is cleared. The receipt stays attached.
      #
      # @example
      #   client.expenses.update(
      #     "9afcd96e-caf8-40a1-96c9-1af16d0bc804",
      #     {
      #       description: 'Updated description',
      #       ledger_account_id: '05ba2a61-a0cc-4736-9000-89fb361e85c8',
      #       expense_type: 'cost',
      #       vat_date: '2026-01-15',
      #       delivery_period: '2026-01-01',
      #       vat_type: 'btw_type_leverancier_uit_nl',
      #       total_amount_incl_vat: { value: '121.00', currency: 'EUR' }
      #     }
      #   )
      #
      def update(id, payload)
        client.put(make_path("/v5/expenses/#{id}"), payload)
      end

      ##
      # Attaches a receipt to an Expense using the POST /v5/expenses/{id}/receipt endpoint,
      # and returns the expense.
      # https://developer.jortt.nl/#attachreceiptv5
      #
      # +receipt_id+ is the identifier of a receipt in the inbox, uploaded through
      # POST /v5/inbox/receipts.
      #
      # @example
      #   client.expenses.attach_receipt(
      #     "9afcd96e-caf8-40a1-96c9-1af16d0bc804",
      #     { receipt_id: '1aa9cd93-aa14-4184-ba01-1fa2776d2e2d' }
      #   )
      #
      def attach_receipt(id, payload)
        client.post(make_path("/v5/expenses/#{id}/receipt"), payload)
      end
    end
  end
end
