# frozen_string_literal: true

require 'debug'
require 'rspec'
require 'rspec/its'
require 'webmock/rspec'
require 'vcr'
require 'jortt'

PRODUCTION = {
  site: 'https://api.jortt.nl',
  oauth_provider: 'https://app.jortt.nl/oauth-provider/oauth',
}.freeze
ACCEPTANCE = {
  site: 'https://api.acc.jortt.nl',
  oauth_provider: 'https://app.acc.jortt.nl/oauth-provider/oauth',
}.freeze

DOWNLOAD_LOCATION = '"download_location":"https://files.jortt.nl/invoice.pdf"'
UUID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/.freeze

# The cassettes are public: GET /v5/organizations/me is recorded without who owns the
# administration and how to reach or pay them.
ORGANIZATION_DETAILS = %w[
  company_name_line_2
  address_street
  address_postal_code
  address_city
  tax_registration_number
  chamber_of_commerce_number
  vat_tax_number
  bank_account_iban
  bank_account_bban
  bank_account_bic
  bank_account_holder_name
  website
  phonenumber
  invoice_from_email
].freeze
REDACTED = '[redacted]'

ENV['JORTT_CLIENT_ID'] ||= 'client-id'
ENV['JORTT_CLIENT_SECRET'] ||= 'client-secret'

VCR.configure do |c|
  c.cassette_library_dir = 'spec/fixtures/vcr_cassettes'
  c.hook_into :webmock
  c.configure_rspec_metadata!
  # CI only replays: a missing cassette fails there rather than sending the placeholder
  # credentials to the production API, which answers invalid_client and then throttles.
  c.default_cassette_options = {record: ENV['CI'] ? :none : :once}

  # Recorded against JORTT_SITE_URL, replayed against production, so rewrite the base URL in
  # both the request line and the absolute URLs the API returns in `_links`.
  c.before_record do |i|
    # Throttled: jortt_client waits and asks again, so a replay never meets this answer.
    next i.ignore! if i.response.status.code == 429

    {
      ENV['JORTT_SITE_URL'] => PRODUCTION[:site],
      ENV['JORTT_OAUTH_PROVIDER_URL'] => PRODUCTION[:oauth_provider],
    }.each do |recorded, replayed|
      next if recorded.nil? || recorded == replayed

      i.request.uri = i.request.uri.sub(recorded, replayed)
      i.response.body = i.response.body.gsub(recorded, replayed)
    end

    i.request.headers.delete('Authorization')
    i.response.headers.delete('Set-Cookie')
    # Names the recording environment's hosts, and no spec reads it.
    i.response.headers.delete('Content-Security-Policy')

    # Served by file storage rather than the API, so the rewrite above does not reach it.
    i.response.body = i.response.body.gsub(/"download_location":"[^"]*"/, DOWNLOAD_LOCATION)

    body = begin
      JSON.parse(i.response.body)
    rescue JSON::ParserError
      nil
    end
    i.response.body = body.merge('access_token' => 'access_token').to_json if body&.key?('access_token')

    if URI(i.request.uri).path == '/v5/organizations/me' && body&.key?('data')
      organization = body['data']
      ORGANIZATION_DETAILS.each { |field| organization[field] &&= REDACTED }
      Array(organization['owners']).each { |owner| owner['full_name'] = REDACTED }
      i.response.body = body.to_json
    end

    # A trade name carries its own address, email and bank account: keep only what specs read.
    if URI(i.request.uri).path == '/v5/tradenames' && body&.dig('data', 'tradenames')
      body['data']['tradenames'].each do |tradename|
        tradename.each_key do |field|
          tradename[field] = REDACTED if tradename[field].is_a?(String) && !%w[id company_name].include?(field)
        end
      end
      i.response.body = body.to_json
    end
  end
end

# Where the client points this run. Specs assert against these, never a hardcoded host.
def jortt_site_url
  ENV['JORTT_SITE_URL'] || PRODUCTION[:site]
end

def jortt_oauth_provider_url
  ENV['JORTT_OAUTH_PROVIDER_URL'] || PRODUCTION[:oauth_provider]
end

# JORTT_SCOPE replaces the default scope while recording. Jortt issues a token only for the
# levels an application holds, so an application registered for invoicing:admin is refused
# the default invoicing:write. Replays match requests on method and URL, not on the scope.
def jortt_client(env = 'production', scope: nil)
  urls = env == 'production' ? PRODUCTION : ACCEPTANCE
  ENV['JORTT_SITE_URL'] ||= urls[:site]
  ENV['JORTT_OAUTH_PROVIDER_URL'] ||= urls[:oauth_provider]

  with_token_retries do
    Jortt.client(
      ENV['JORTT_CLIENT_ID'],
      ENV['JORTT_CLIENT_SECRET'],
      {site: jortt_site_url, oauth_provider_url: jortt_oauth_provider_url, scope: scope || ENV['JORTT_SCOPE']}.compact,
    )
  end
end

# Every example requests a token, and the provider throttles a burst of them with a 429
# "Retry later" that names no wait. While recording, wait longer each time and ask again.
def with_token_retries
  attempts = 0
  begin
    yield
  rescue OAuth2::Error => e
    attempts += 1
    raise unless e.response&.status == 429 && VCR.current_cassette&.recording? && attempts <= 8

    sleep 5 * attempts
    retry
  end
end

# Jortt sends an invoice in the background and only numbers it then; it cannot be downloaded
# or credited before. Waits for the number while recording; a replay answers at once.
def numbered_invoice(client, id)
  30.times do
    invoice = client.invoices.show(id)
    return invoice if invoice['invoice_number']

    sleep 2 if VCR.current_cassette&.recording?
  end
  fail "Jortt did not number invoice #{id}"
end
