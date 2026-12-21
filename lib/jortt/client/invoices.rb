# frozen_string_literal: true

require_relative 'base'

module Jortt # :nodoc:
  class Client # :nodoc:
    ##
    # Exposes the operations available for a collection of invoices.
    #
    # Line items require +description+, +quantity+, +amount+ and +vat+, where
    # +vat.value+ is a fraction rather than a percentage.
    #
    # Reading needs +invoicing:read+, creating and crediting +invoicing:write+, and every
    # operation that sends an invoice +invoicing:admin+.
    #
    # @see { Jortt::Client.invoices }
    # @see https://developer.jortt.nl/#tag-invoices
    class Invoices < Base
      ##
      # Returns all invoices using the GET /v5/invoices endpoint.
      # https://developer.jortt.nl/#listinvoices
      #
      # @example
      #   client.invoices.index(query: 'Jane')
      #
      # @param [String] query Search for invoices that match this text. Give 3 characters or more
      # @param [String] invoice_status Filter by status: +sent+, +draft+, +unpaid+, +late+ or +paid+
      #
      def index(query: nil, invoice_status: nil)
        params = {query: query, invoice_status: invoice_status}.compact

        client.paginated(make_path('/v5/invoices'), params)
      end

      ##
      # Returns an invoice using the GET /v5/invoices/{id} endpoint.
      # https://developer.jortt.nl/#getinvoice
      #
      # @example
      #   client.invoices.show("9afcd96e-caf8-40a1-96c9-1af16d0bc804")
      #
      def show(id)
        client.get(make_path("/v5/invoices/#{id}"))
      end

      ##
      # Creates a draft Invoice using the POST /v5/invoices endpoint, and returns it.
      # https://developer.jortt.nl/#createinvoice
      #
      # The draft is not sent: send it with {#send_invoice}, or create and send it in one
      # call with {#create_and_send}. A +send_method+ is refused here.
      #
      # @example
      #   client.invoices.create(
      #     customer_id: "9afcd96e-caf8-40a1-96c9-1af16d0bc804",
      #     line_items: [{
      #       description: "Your product",
      #       quantity: "4",
      #       amount: { value: "499.00", currency: "EUR" },
      #       vat: { value: "0.21" }
      #     }]
      #   )
      def create(payload)
        client.post(make_path('/v5/invoices'), payload)
      end

      ##
      # Creates an Invoice and sends it using the POST /v5/invoices/send endpoint.
      # https://developer.jortt.nl/#createandsendinvoice
      #
      # Takes what {#create} takes, plus the +send_method+ (+self+, +email+ or +peppol+), and
      # needs a +customer_id+ and at least one line item. The invoice in the response is
      # still a +draft+: Jortt sends it in the background, and numbers it then. Needs the
      # +invoicing:admin+ scope.
      #
      # @example
      #   client.invoices.create_and_send(
      #     customer_id: "9afcd96e-caf8-40a1-96c9-1af16d0bc804",
      #     send_method: "email",
      #     line_items: [{
      #       description: "Your product",
      #       quantity: "4",
      #       amount: { value: "499.00", currency: "EUR" },
      #       vat: { value: "0.21" }
      #     }]
      #   )
      def create_and_send(payload)
        client.post(make_path('/v5/invoices/send'), payload)
      end

      ##
      # Sends a draft Invoice, or mails a sent one again, using the POST /v5/invoices/{id}/send
      # endpoint. https://developer.jortt.nl/#sendinvoice
      #
      # Needs the +invoicing:admin+ scope.
      #
      # @example
      #   client.invoices.send_invoice("9afcd96e-caf8-40a1-96c9-1af16d0bc804", send_method: "email")
      #
      def send_invoice(id, payload)
        client.post(make_path("/v5/invoices/#{id}/send"), payload)
      end

      ##
      # Creates a draft credit Invoice for an Invoice using the POST /v5/invoices/{id}/credit
      # endpoint. https://developer.jortt.nl/#creditinvoice
      #
      # Send the credit invoice with {#send_invoice}, or credit and send in one call with
      # {#credit_and_send}.
      #
      # @example
      #   client.invoices.credit("9afcd96e-caf8-40a1-96c9-1af16d0bc804")
      #
      def credit(id)
        client.post(make_path("/v5/invoices/#{id}/credit"))
      end

      ##
      # Credits an Invoice and sends the credit Invoice using the
      # POST /v5/invoices/{id}/credit/send endpoint.
      # https://developer.jortt.nl/#creditandsendinvoice
      #
      # The credit invoice in the response is still a +draft+: Jortt sends it in the
      # background. Needs the +invoicing:admin+ scope.
      #
      # @example
      #   client.invoices.credit_and_send("9afcd96e-caf8-40a1-96c9-1af16d0bc804", send_method: "email")
      #
      def credit_and_send(id, payload)
        client.post(make_path("/v5/invoices/#{id}/credit/send"), payload)
      end

      ##
      # Returns an invoice PDF download link using the GET /v5/invoices/{id}/download endpoint.
      # https://developer.jortt.nl/#downloadinvoice
      #
      # The link expires after 10 minutes. A draft has no PDF yet.
      #
      # @example
      #   client.invoices.download("9afcd96e-caf8-40a1-96c9-1af16d0bc804")
      #
      def download(id)
        client.get(make_path("/v5/invoices/#{id}/download"))
      end
    end
  end
end
