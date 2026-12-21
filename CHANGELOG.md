# Changelog

All notable changes to this gem are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [8.0.0] - Unreleased

Every request now targets the `/v5` API, which replaces `/v3`: the scopes, sending invoices and
several fields change. See [UPGRADING.md](UPGRADING.md) for a migration guide. 7.0.0 was never
published to RubyGems, so this is the first release after 6.1.0 and carries 7.0.0 as well.

### Added

- `invoices.create_and_send`, backed by `POST /v5/invoices/send`.
- `invoices.send_invoice`, which sends a draft invoice or mails a sent one again.
- `invoices.credit_and_send`, backed by `POST /v5/invoices/{id}/credit/send`.
- `customers.index(archived:)`, which lists the archived customers instead of the active ones.
- `expenses.index(has_receipt:, query:)`, and `asset` as an `expense_type`.
- `ledger_accounts.default_id`, the ledger account a line item without one is booked on.

### Changed

- **Breaking.** All requests go to `/v5`.
- **Breaking.** `Jortt::Client::DEFAULT_SCOPE` is `invoicing:write bookkeeping:read`: Jortt
  replaces the scopes per resource with scopes per module. Applications need to register the new
  scopes, one level per module, and request exactly the levels they hold. Sending an invoice
  needs `invoicing:admin`, writing expenses `bookkeeping:write`.
- **Breaking.** Money objects key on `value` instead of `amount`: `{value: "12.34", currency: "EUR"}`.
- **Breaking.** `invoices.create` creates a draft and refuses `send_method`; use
  `invoices.create_and_send`. It returns the whole invoice instead of its `id`.
- **Breaking.** `invoices.credit(id)` takes no payload and creates a draft credit invoice; use
  `invoices.credit_and_send(id, send_method:)` to send it.
- **Breaking.** `customers.update` replaces the customer and returns it, instead of changing the
  fields sent and returning `true`.
- **Breaking.** `customers.delete` archives the customer.
- **Breaking.** `customers.vats` no longer returns the customer's `id`.
- **Breaking.** `expenses.create` and `update` take `total_amount_incl_vat` instead of
  `raw_total_amount`, and a cost is positive. `expenses.update` is a `PUT` that replaces the
  expense, and returns it; `expenses.attach_receipt` returns the expense.
- **Breaking.** A balance booking takes a `side`, `debit` or `credit`, and a total that is never
  negative, instead of a total signed by that side.
- **Breaking.** A discount is a fraction instead of a percentage, `0.1` for 10%: the
  `percentage` of an invoice discount and the `default_discount_percentage` of a customer.
- **Breaking.** `label_ids` replaces the `default_label_id` of a customer.
- **Breaking.** An email send that leaves out `attachments` sends the files of the email
  template, and mails you a copy when your organization copies the emails it sends.
- **Breaking.** In an invoice the `total_amount_ex_vat` of a line is the total of the line
  instead of the price of one unit, and `invoice_delivery_period` is named `delivery_period`.
- **Breaking.** `expenses.index` renames `delivery_date_from:` and `delivery_date_till:` to
  `delivery_period_from:` and `delivery_period_till:`.
- Paginated methods follow the page numbers `/v5` links to.

### Security

- The `oauth2` dependency moved from `~> 2.0.5` to `~> 2.1` for
  [GHSA-h4fh-g8xf-8255](https://github.com/ruby-oauth/oauth2/security/advisories/GHSA-h4fh-g8xf-8255):
  before 2.1.0, `oauth2` follows a cross-origin redirect and replays the request's credentials
  to it; 2.1.0 refuses to follow it. Applications that depend on `oauth2` directly need to
  upgrade with it.

## [7.0.0] - 2026-09-01

Every request now targets the `/v3` API, which renames several fields. See
[UPGRADING.md](UPGRADING.md) for a migration guide.

### Added

- Expenses resource: `expenses.index`, `show`, `create`, `update` and `attach_receipt`.
- Organizations resource: `organizations.me`.
- Tradenames resource: `tradenames.index`.
- Support for the authorization code grant type, alongside client credentials.
- `Jortt::Client::DEFAULT_SCOPE`, so an extra scope can be requested without restating the
  whole list: `scope: "#{Jortt::Client::DEFAULT_SCOPE} expenses:write"`.
- `expenses:read` and `organizations:read` in the default scope.
- `Jortt::Client::ServerError`, raised for `5xx` responses. `Jortt::Client::JorttError` still
  covers `4xx`, and both inherit from `Jortt::Client::Error`.
- `customers.vats`, replacing `customers.vat_percentages`.
- A `site:` option that includes a path is now honoured when building resource paths.

### Changed

- **Breaking.** All requests go to `/v3`. The unversioned and `/v1` endpoints used by 5.x and
  6.x are being discontinued by Jortt.
- **Breaking.** Money objects key on `amount` instead of `value`:
  `{amount: "12.34", currency: "EUR"}`. Applies to `invoice_total`, `invoice_total_incl_vat`,
  `invoice_due_amount` and every line item amount.
- **Breaking.** VAT is an object whose `value` is a fraction rather than a percentage:
  `vat: {value: "0.21", category: nil}` instead of `vat: 21.0`.
- **Breaking.** Invoice line items rename `units` to `quantity`, `amount_per_unit` to `amount`,
  and `total_amount_excl_vat` to `total_amount_ex_vat`.
- **Breaking.** Invoice responses are flat. `invoice_id` is now `id`, and the nested `recipient`
  object is replaced by `customer_*` fields.
- **Breaking.** `customers.vat_percentages` returns a `vats` array of `{value:, category:}`
  objects rather than a `vat_percentages` hash of named rates.
- POST and PUT payloads are sent as JSON in the request body.
- **Breaking.** The `oauth2` dependency moved from `~> 1.4.4` to `~> 2.0.5`. Applications that
  depend on `oauth2` directly need to upgrade with it.
- Ruby 2.7 through 3.3 are covered by CI.

### Deprecated

- `customers.vat_percentages` is an alias for `customers.vats`. The endpoint no longer returns
  percentages, so the response shape changed even when calling through the alias.

### Removed

- **Breaking.** `expenses.index` no longer accepts `query:`. The `/v3` endpoint dropped
  free-text search, so passing it raises `ArgumentError`. Filter by date range or
  `expense_type` instead.

### Fixed

- A `4xx` response carrying a bare message string under `error` instead of the usual error
  object raises `Jortt::Client::JorttError`, where it used to raise `TypeError`.

## [6.1.0] - 2021-09-29

### Added

- `customers.vat_percentages`, backed by `GET /customers/{id}/vat-percentages`.

## [6.0.0] - 2021-02-24

### Added

- Customer and invoice endpoints for the OAuth API.
- `ledger_accounts.index`.
- `invoices.credit`.
- Automatic pagination — `index` returns an enumerator that fetches pages on demand.
- `Jortt::Client::JorttError`, carrying the `code`, `key`, `message` and `details` returned by
  the API.

## [5.0.0] - 2020-09-22

Never tagged in git. The version was bumped in commit
[`2abf7bf`](https://github.com/jorttbv/jortt-ruby/commit/2abf7bf).

### Changed

- **Breaking.** First release against the new Jortt OAuth API. Integrations on the legacy API
  should stay on [4.2.0](https://github.com/jorttbv/jortt-ruby/tree/v4.2.0).

## Earlier releases

This changelog was introduced in 7.0.0, so releases before 5.0.0 are not reconstructed here.
See the [tags](https://github.com/jorttbv/jortt-ruby/tags) and commit history for
[4.2.0](https://github.com/jorttbv/jortt-ruby/tree/v4.2.0) (2017-06-26),
[3.0.0](https://github.com/jorttbv/jortt-ruby/tree/v3.0.0) (2016-02-08),
[2.0.0](https://github.com/jorttbv/jortt-ruby/tree/v2.0.0) (2015-08-19),
[1.0.1](https://github.com/jorttbv/jortt-ruby/tree/v1.0.1) and
[1.0.0](https://github.com/jorttbv/jortt-ruby/tree/v1.0.0) (2014-04-18), and
[0.0.1](https://github.com/jorttbv/jortt-ruby/tree/v0.0.1) (2014-03-28).

[8.0.0]: https://github.com/jorttbv/jortt-ruby/compare/793ade7...master
[7.0.0]: https://github.com/jorttbv/jortt-ruby/compare/v6.1.0...793ade7
[6.1.0]: https://github.com/jorttbv/jortt-ruby/compare/v6.0.0...v6.1.0
[6.0.0]: https://github.com/jorttbv/jortt-ruby/compare/2abf7bf...v6.0.0
[5.0.0]: https://github.com/jorttbv/jortt-ruby/compare/v4.2.0...2abf7bf
