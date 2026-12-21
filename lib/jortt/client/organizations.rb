# frozen_string_literal: true

require_relative 'base'

module Jortt # :nodoc:
  class Client # :nodoc:
    ##
    # Exposes the operations available for the Organization logged in.
    #
    # @see { Jortt::Client.organizations }
    class Organizations < Base
      ##
      # Returns the Organization associated with the credentials
      # using the GET /v5/organizations/me endpoint.
      # https://developer.jortt.nl/#getcurrentorganization
      #
      # @example
      #   client.organizations.me
      #
      def me
        client.get(make_path('/v5/organizations/me'))
      end
    end
  end
end
