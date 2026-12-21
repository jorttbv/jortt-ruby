# Jortt REST API client

[![rspec Actions Status](https://github.com/jorttbv/jortt-ruby/workflows/rspec/badge.svg)](https://github.com/jorttbv/jortt-ruby/actions)

A Ruby interface to the [Jortt](https://www.jortt.nl/) REST API.

See https://developer.jortt.nl/ for the API documentation.

> **Note**
> This version targets the OAuth API. If you are still on the legacy API, use
> [version 4.2.0](https://github.com/jorttbv/jortt-ruby/tree/v4.2.0) of this gem.

> **Upgrading from 7.x or 6.x?** Version 8.0 moves every request to the `/v5` API, which
> replaces the scopes, splits creating an invoice from sending it and renames several fields.
> See [UPGRADING.md](UPGRADING.md) for the migration guide, and
> [CHANGELOG.md](CHANGELOG.md) for the full list of changes.

## Installation

Add the gem to your `Gemfile`:

```ruby
gem 'jortt'
```

Then run `bundle install`. Or install it directly:

```
gem install jortt
```

The gem requires Ruby 2.7 or newer.

## Getting started

Create a client with the client credentials grant type:

```ruby
jortt = Jortt.client('<your-client-id>', '<your-client-secret>')
```

Or with the authorization code grant type:

```ruby
jortt = Jortt.client(
  '<your-client-id>',
  '<your-client-secret>',
  scope: 'invoicing:read',
  access_token: '<access-token>',
  refresh_token: '<refresh-token>',
  expires_at: 1657896798
)
```

You can use the [oauth2 gem](https://github.com/oauth-xx/oauth2) to request an access and
refresh token.

### Scopes

A scope is a module and a level, `module:level`. See
[Scopes](https://developer.jortt.nl/#scopes) for the list. At the API a level includes the ones
below it: a token with `invoicing:write` also reads. A token request is stricter: Jortt issues
only the levels your application holds, and an application you register under Settings > API
holds one level per module. So request the levels you registered, not the ones an endpoint asks
for.

Without a `scope:` option the client requests `Jortt::Client::DEFAULT_SCOPE`:

```
invoicing:write bookkeeping:read
```

That fits an application registered with Invoicing: write and Bookkeeping: read. It reads and
writes customers and invoices, lists tradenames, and reads expenses and the organization. Two
things need a higher level, and then a `scope:` of your own:

- Sending an invoice (`invoices.create_and_send`, `send_invoice` and `credit_and_send`) needs
  `invoicing:admin`.
- Writing expenses needs `bookkeeping:write`.

Register the level with Jortt first, then request exactly that level. An application that sends
invoices is registered with Invoicing: admin, and Jortt refuses it `invoicing:write`:

```ruby
jortt = Jortt.client(
  '<your-client-id>',
  '<your-client-secret>',
  scope: 'invoicing:admin bookkeeping:read'
)
```

One that writes expenses requests `invoicing:write bookkeeping:write`. A token request Jortt
refuses raises `OAuth2::Error` with `invalid_scope` from `Jortt.client`.

## Available operations

| Resource | Operations |
| --- | --- |
| `jortt.customers` | `index(query:, archived:)`, `show(id)`, `create(payload)`, `update(id, payload)`, `delete(id)`, `direct_debit_mandate(id)`, `vats(id)` |
| `jortt.invoices` | `index(query:, invoice_status:)`, `show(id)`, `create(payload)`, `create_and_send(payload)`, `send_invoice(id, payload)`, `credit(id)`, `credit_and_send(id, payload)`, `download(id)` |
| `jortt.expenses` | `index(vat_date_from:, vat_date_till:, delivery_period_from:, delivery_period_till:, expense_type:, has_receipt:, query:)`, `show(id)`, `create(payload)`, `update(id, payload)`, `attach_receipt(id, payload)` |
| `jortt.ledger_accounts` | `index`, `default_id` |
| `jortt.organizations` | `me` |
| `jortt.tradenames` | `index` |

`customers.index`, `invoices.index` and `expenses.index` are paginated, and return an
enumerator that fetches pages on demand. `customers.delete` returns `true`; every other method
returns the `data` of the response: a create, update or send returns the whole record.

`update` replaces the record: a field the payload leaves out is cleared, or reset to what a
create gives it. Send the complete record rather than only what changed.

## Usage examples

### Customers

`customers.index` returns an enumerator that fetches each page of customers as you read it.
Call `.to_a`, or iterate it, to get the records. Each iteration starts again at the first page,
so keep the array from `.to_a` if you read the records more than once.

```ruby
jortt.customers.index.to_a
# => [{
#      "id" => "f8fd3e4e-da1c-43a7-892f-1410ac13e38a",
#      "is_private" => true,
#      "customer_name" => "Jortt",
#      "address_street" => "Rozengracht 75a",
#      ...
#    }]

jortt.customers.index(query: 'Jortt').each { |customer| puts customer['customer_name'] }
```

`query` searches for customers matching the text, and needs three characters or more.

Creating a customer:

```ruby
jortt.customers.create(
  is_private: true,
  customer_name: 'Jortt',
  address_street: 'Rozengracht 75a',
  address_postal_code: '1016LR',
  address_city: 'Amsterdam'
)
```

`customers.delete` archives the customer: its invoices stay, and
`customers.index(archived: true)` lists it.

The VAT rates valid for a customer:

```ruby
jortt.customers.vats('9afcd96e-caf8-40a1-96c9-1af16d0bc804')
# => {"vats" => [{"value" => "0.21", "category" => nil}, ...]}
```

Each `value` is a fraction, not a percentage: `"0.21"` means 21%.

### Invoices

```ruby
jortt.invoices.show('934d59dd-76f6-4716-9e0f-82a618e1be21')
# => {
#      "id" => "934d59dd-76f6-4716-9e0f-82a618e1be21",
#      "invoice_status" => "sent",
#      "invoice_number" => "202009-226",
#      "invoice_date" => "2020-09-24",
#      "invoice_due_date" => "2020-10-24",
#      "invoice_total" => {"value" => "1996.00", "currency" => "EUR"},
#      "invoice_total_incl_vat" => {"value" => "2415.16", "currency" => "EUR"},
#      "invoice_due_amount" => {"value" => "2415.16", "currency" => "EUR"},
#      "customer_id" => "e1c5e15b-e34e-423e-a291-4ed43226a190",
#      "customer_company_name" => "Zilverline B.V.",
#      "customer_attn" => nil,
#      "customer_address_street" => "Cruquisweg 109F",
#      "customer_address_city" => "Amsterdam",
#      "customer_address_postal_code" => "1111SX",
#      "customer_address_country_code" => "NL",
#      "customer_address_country_name" => "Nederland",
#      "line_items" => [
#        {
#          "description" => "Your product",
#          "quantity" => "4.0",
#          "amount" => {"value" => "499.00", "currency" => "EUR"},
#          "vat" => {"value" => "0.21", "category" => nil},
#          "total_amount_ex_vat" => {"value" => "1996.00", "currency" => "EUR"},
#          "ledger_account_id" => "05ba2a61-a0cc-4736-9000-89fb361e85c8"
#        }
#      ],
#      ...
#    }
```

The customer details are flat fields with a `customer_` prefix — there is no nested `recipient`
object.

Searching invoices, optionally filtered by status (`sent`, `draft`, `unpaid`, `late` or
`paid`):

```ruby
jortt.invoices.index(query: '202001-002', invoice_status: 'draft').to_a
# => [{
#      "id" => "f8fd3e4e-da1c-43a7-892f-1410ac13e38a",
#      "invoice_status" => "draft",
#      "customer_id" => "f8fd3e4e-da1c-43a7-892f-1410ac13e38a",
#      "invoice_number" => "202001-002",
#      "invoice_date" => "2020-02-23",
#      ...
#    }]
```

Creating an invoice and sending it in one call. Each line item needs `description`,
`quantity`, `amount` and `vat`; an amount is a string of at most two decimals, and `vat.value`
is a fraction rather than a percentage. `send_method` is `email`, `self` or `peppol`:

```ruby
jortt.invoices.create_and_send(
  customer_id: 'f8fd3e4e-da1c-43a7-892f-1410ac13e38a',
  send_method: 'email',
  invoice_date: '2020-02-23',
  delivery_period: '2020-02-01',
  payment_term: 14,
  net_amounts: true,
  introduction: 'example',
  remarks: 'example',
  payment_method: 'pay_later',
  line_items: [
    {
      description: 'this is a description example',
      quantity: '3.14',
      amount: {value: '365.00', currency: 'EUR'},
      vat: {value: '0.21'},
      ledger_account_id: 'f8fd3e4e-da1c-43a7-892f-1410ac13e38a'
    }
  ],
  reference: '123'
)
```

The invoice it returns is still a `draft`: Jortt sends it in the background, and only gives it
its `invoice_number` then. Read it again with `invoices.show` until `invoice_status` is `sent`.

`invoices.create` takes the same fields but `send_method`, and creates a draft. Send a draft
later with `invoices.send_invoice`:

```ruby
draft = jortt.invoices.create(customer_id: 'f8fd3e4e-da1c-43a7-892f-1410ac13e38a', line_items: [...])
jortt.invoices.send_invoice(draft['id'], send_method: 'email')
```

Crediting an invoice and sending the credit invoice, and fetching a PDF download link:

```ruby
jortt.invoices.credit_and_send('934d59dd-76f6-4716-9e0f-82a618e1be21', send_method: 'email')
jortt.invoices.download('934d59dd-76f6-4716-9e0f-82a618e1be21')
```

`invoices.credit(id)` creates the credit invoice as a draft instead. The download link expires
after 10 minutes, and a draft has no PDF yet.

### Expenses

`expenses.index` returns an enumerator that fetches each page of expenses as you read it. All
of its filters are optional. Format `vat_date_from`, `vat_date_till`, `delivery_period_from` and
`delivery_period_till` as `YYYY-MM-DD`, set `expense_type` to `cost`, `income`, `balance` or
`asset`, `has_receipt` to `true` or `false`, and `query` to search the description, the expense
number and the total:

```ruby
jortt.expenses.index(vat_date_from: '2026-01-01', vat_date_till: '2026-03-31').to_a
jortt.expenses.show('9afcd96e-caf8-40a1-96c9-1af16d0bc804')
```

Creating an expense requires `expense_type`, `description`, `ledger_account_id` and
`total_amount_incl_vat`; which other fields it needs depends on the type, as listed in the
[API documentation](https://developer.jortt.nl/#createexpensev5). A balance booking is never
negative, and takes the `side` of its ledger account, `debit` or `credit`. A cost is positive,
and its `vat_line_items` carry the `vat_amount` only, since a `vat` percentage is for income:

```ruby
jortt.expenses.create(
  description: 'Office equipment',
  ledger_account_id: '05ba2a61-a0cc-4736-9000-89fb361e85c8',
  expense_type: 'cost',
  vat_date: '2026-01-15',
  delivery_period: '2026-01-01',
  vat_type: 'btw_type_leverancier_uit_nl',
  total_amount_incl_vat: {value: '121.00', currency: 'EUR'},
  vat_line_items: [{vat_amount: {value: '21.00', currency: 'EUR'}}]
)
```

`expenses.update` takes the same fields, and requires the same ones, so send the complete
expense rather than only what changed. It leaves the receipt attached:

```ruby
jortt.expenses.update('9afcd96e-caf8-40a1-96c9-1af16d0bc804', payload)
```

`expenses.attach_receipt` attaches a receipt from the inbox to an expense. Upload the receipt
through `POST /v5/inbox/receipts` first, then pass the identifier it returns:

```ruby
jortt.expenses.attach_receipt(
  '9afcd96e-caf8-40a1-96c9-1af16d0bc804',
  receipt_id: '1aa9cd93-aa14-4184-ba01-1fa2776d2e2d'
)
```

Creating, updating and attaching receipts all need the `bookkeeping:write` scope. See
[Scopes](#scopes).

### Ledger accounts, organizations and tradenames

```ruby
jortt.ledger_accounts.index       # ledger accounts available to invoice line items
jortt.ledger_accounts.default_id  # the one a line item without one is booked on
jortt.organizations.me            # the organization the credentials belong to
jortt.tradenames.index            # the tradenames of that organization
```

## Error handling

The gem raises `Jortt::Client::Error` for any failed request. Two subclasses carry the details:

- `Jortt::Client::JorttError` for a `4xx` response, with `code`, `key`, `message` and `details`.
  `key` is constant, such as `params.invalid` or `scopes.insufficient`; see
  [Errors](https://developer.jortt.nl/#errors).
- `Jortt::Client::ServerError` for a `5xx` response, with `status`, `message` and `body`.

```ruby
begin
  jortt.invoices.create_and_send(payload)
rescue Jortt::Client::JorttError => e
  warn "#{e.key}: #{e.message}"
  warn e.details.inspect
rescue Jortt::Client::ServerError => e
  warn "Jortt is unavailable (#{e.status})"
end
```

Rescue `Jortt::Client::Error` to catch both.

## Development

### Running tests

`bundle install` and then `rake spec` or `rspec spec`.

Most specs replay VCR cassettes recorded against a real Jortt administration. To record one,
delete its cassette under `spec/fixtures/vcr_cassettes` and run the spec with the credentials
of an application registered for `invoicing:admin` and `bookkeeping:read`:

```
JORTT_CLIENT_ID=... JORTT_CLIENT_SECRET=... JORTT_SCOPE='invoicing:admin bookkeeping:read' \
JORTT_SITE_URL=https://api.acc.jortt.nl JORTT_OAUTH_PROVIDER_URL=https://app.acc.jortt.nl/oauth-provider/oauth \
bundle exec rspec
```

`JORTT_SCOPE` replaces the default scope for the recording: Jortt refuses `invoicing:write` to
an application registered for `invoicing:admin`.

Record against an administration of its own, with one trade name and nothing else: the specs
create and archive their own customers and send their own invoices (`send_method: 'self'`, so no
email goes out). The cassettes are public, so do not record against an administration with real
customers.

The cassettes are rewritten to the production URLs. The access token is scrubbed, and of the
organization and its trade names only the `id` is recorded: every other text is replaced. CI
only replays cassettes, so commit them: a spec without one fails there.

### Building the gem

`rake build` and then `rake install` to test it locally (`irb` followed
by `require 'jortt/client'` and do your stuff).

### Releasing the gem

Make a fix, commit and push. Make sure the build is green. Then bump the
version (edit `lib/jortt/client/version.rb`) and move the unreleased entries in
[CHANGELOG.md](CHANGELOG.md) under the new version heading. Add a section to
[UPGRADING.md](UPGRADING.md) as well if the release breaks anything. Now `rake release` and
follow the instructions (you need a rubygems.org account and permissions ;-)).

Otherwise `gem build jortt.gemspec` and `gem push jortt-[version].gem`.
