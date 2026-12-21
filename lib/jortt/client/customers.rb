# frozen_string_literal: true

require_relative 'base'

module Jortt # :nodoc:
  class Client # :nodoc:
    ##
    # Exposes the operations available for a collection of customers.
    #
    # Reading needs the read level of +invoicing+, +bookkeeping+ or +hours_and_projects+;
    # creating, updating and deleting need +invoicing:write+.
    #
    # @see { Jortt::Client.customers }
    # @see https://developer.jortt.nl/#tag-customers
    class Customers < Base
      ##
      # Returns all customers using the GET /v5/customers endpoint.
      # https://developer.jortt.nl/#listcustomers
      #
      # @example
      #   client.customers.index(query: 'Jane')
      #
      # @param [String] query Search for customers that match this text. Give 3 characters or more
      # @param [Boolean] archived +true+ lists the archived customers instead of the active ones
      #
      def index(query: nil, archived: nil)
        params = {query: query, archived: archived}.compact

        client.paginated(make_path('/v5/customers'), params)
      end

      ##
      # Returns a customer using the GET /v5/customers/{id} endpoint.
      # https://developer.jortt.nl/#getcustomer
      #
      # @example
      #   client.customers.show("9afcd96e-caf8-40a1-96c9-1af16d0bc804")
      #
      def show(id)
        client.get(make_path("/v5/customers/#{id}"))
      end

      ##
      # Creates a Customer using the POST /v5/customers endpoint, and returns it.
      # https://developer.jortt.nl/#createcustomer
      #
      # @example
      #   client.customers.create(
      #     is_private: false,
      #     customer_name: 'Nuka-Cola Corporation',
      #     address_street: 'Vault 11',
      #     address_postal_code: '1111AA',
      #     address_city: 'Mojave Wasteland'
      #   )
      #
      def create(payload)
        client.post(make_path('/v5/customers'), payload)
      end

      ##
      # Replaces a Customer using the PUT /v5/customers/{id} endpoint, and returns it.
      # https://developer.jortt.nl/#updatecustomer
      #
      # The payload is the customer's new state: a field left out is cleared, or reset to
      # what {#create} gives it. To change one field, send back what {#show} returns with
      # that field changed, leaving out the fields the endpoint does not take, such as
      # +id+ and +archived+.
      #
      # @example
      #   client.customers.update(
      #     "9afcd96e-caf8-40a1-96c9-1af16d0bc804",
      #     { is_private: true, customer_name: 'Jane Doe', address_extra_information: 'foobar' }
      #   )
      #
      def update(id, payload)
        client.put(make_path("/v5/customers/#{id}"), payload)
      end

      ##
      # Archives a Customer using the DELETE /v5/customers/{id} endpoint. The customer's
      # invoices stay, and {#index} lists it with +archived: true+.
      # https://developer.jortt.nl/#deletecustomer
      #
      # @example
      #   client.customers.delete("9afcd96e-caf8-40a1-96c9-1af16d0bc804")
      #
      def delete(id)
        client.delete(make_path("/v5/customers/#{id}"))
      end

      ##
      # Send direct debit authorization to a Customer using
      # POST /v5/customers/{id}/direct_debit_mandate.
      # https://developer.jortt.nl/#requestdirectdebitmandate
      #
      # @example
      #   client.customers.direct_debit_mandate("9afcd96e-caf8-40a1-96c9-1af16d0bc804")
      #
      def direct_debit_mandate(id)
        client.post(make_path("/v5/customers/#{id}/direct_debit_mandate"))
      end

      ##
      # Get the vats valid for a Customer using the
      # GET /v5/customers/{id}/vat_percentages endpoint.
      # https://developer.jortt.nl/#getcustomervatpercentages
      #
      # Each +value+ is a fraction, the highest first:
      #
      #   { "vats" => [{ "value" => "0.21", "category" => nil }] }
      #
      # @example
      #   client.customers.vats("9afcd96e-caf8-40a1-96c9-1af16d0bc804")
      #
      def vats(id)
        client.get(make_path("/v5/customers/#{id}/vat_percentages"))
      end

      # @deprecated Use {#vats}. Version 7.0 renamed this method, because the endpoint no
      #   longer returns percentages.
      alias vat_percentages vats
    end
  end
end
