# Upgrading

7.0 was never published to RubyGems. Coming from 6.x, read both sections below: first
[6.x to 7.0](#6x-to-70), then [7.x to 8.0](#7x-to-80). Where they disagree, 8.0 wins: money
objects, for one, are back to `value`.

## 7.x to 8.0

Every request now goes to the `/v5` API, which replaces `/v3`. See
[Changes from v3](https://developer.jortt.nl/#changes-from-v3) in the API documentation for
everything that changed in the API itself; below is what changes for a client of this gem.

As with 7.0, sending an old field name fails loudly: `/v5` refuses a request body with a field
it does not declare, and the gem raises `Jortt::Client::JorttError` with the key
`params.invalid`. Reading an old key fails silently and gives `nil`.

### At a glance

| | 7.x | 8.0 |
| --- | --- | --- |
| Scopes | `invoices:*`, `customers:*`, `expenses:*`, `organizations:read` | `invoicing:*`, `bookkeeping:*` |
| Money object | `{amount: "12.34", currency: "EUR"}` | `{value: "12.34", currency: "EUR"}` |
| Create and send an invoice | `invoices.create(send_method: ...)` | `invoices.create_and_send(send_method: ...)` |
| Send a draft invoice | — | `invoices.send_invoice(id, send_method: ...)` |
| Credit and send | `invoices.credit(id, send_method: ...)` | `invoices.credit_and_send(id, send_method: ...)` |
| Credit as a draft | — | `invoices.credit(id)` |
| `customers.update` | changes the fields sent, returns `true` | replaces the customer, returns it |
| `customers.delete` | deletes | archives |
| `customers.vats` | `{"id" => ..., "vats" => [...]}` | `{"vats" => [...]}` |
| Expense total | `raw_total_amount` | `total_amount_incl_vat`, a cost positive |
| Balance booking | total signed by the side | total never negative, with `side` |
| Discount of 10% | `10` | `0.1` |
| Expense delivery filters | `delivery_date_from:`, `delivery_date_till:` | `delivery_period_from:`, `delivery_period_till:` |
| `expenses.update`, `attach_receipt` | return `true` | return the expense |

### 1. Scopes are per module

The scopes per resource are replaced by one scope per module and level, `module:level`.
`Jortt::Client::DEFAULT_SCOPE` is now `invoicing:write bookkeeping:read`. Register the new
levels for your application with Jortt before upgrading, under Settings > API: one level per
module.

At the API a level includes the ones below it, but Jortt issues a token only for the levels the
application holds. So the default fits an application registered with Invoicing: write and
Bookkeeping: read, and no other. An application that sends invoices is registered with
Invoicing: admin and passes its own scope, where 7.x sent with the default:

```ruby
Jortt.client(id, secret, scope: 'invoicing:admin bookkeeping:read')
```

A token request for a level the application does not hold raises `OAuth2::Error` with
`invalid_scope` from `Jortt.client`.

| Needs | 7.x | 8.0 |
| --- | --- | --- |
| Customers and invoices, read | `customers:read`, `invoices:read` | `invoicing:read` |
| Customers and invoices, write | `customers:write`, `invoices:write` | `invoicing:write` |
| Sending an invoice | `invoices:write` | `invoicing:admin` |
| Tradenames | `organizations:read` | `invoicing:write` or `account:write` |
| The organization | `organizations:read` | any read scope |
| Expenses, read | `expenses:read` | `bookkeeping:read` |
| Expenses, write | `expenses:write` | `bookkeeping:write` |

A request the token has no scope for raises `JorttError` with the key `scopes.insufficient`,
now with code `403` instead of `401`.

### 2. Money objects use `value` again

Every amount, in both requests and responses, keys on `value`, as in 6.x. The value is a string
of at most two decimals; a JSON number, or a third decimal, is refused.

```ruby
# 7.x
invoice.dig('invoice_due_amount', 'amount')
{amount: {amount: '499.00', currency: 'EUR'}, vat: {value: '0.21', category: nil}}

# 8.0
invoice.dig('invoice_due_amount', 'value')
{amount: {value: '499.00', currency: 'EUR'}, vat: {value: '0.21'}}
```

### 3. Creating an invoice no longer sends it

`invoices.create` creates a draft, and refuses a `send_method`. Create and send in one call with
`invoices.create_and_send`, which needs a `customer_id` and at least one line item. Send a draft
created earlier with `invoices.send_invoice`:

```ruby
# 7.x
jortt.invoices.create(customer_id: id, send_method: 'email', line_items: [...])

# 8.0
jortt.invoices.create_and_send(customer_id: id, send_method: 'email', line_items: [...])
```

Both return the whole invoice instead of its `id` only. The invoice `create_and_send` returns is
still a `draft` without an `invoice_number`: Jortt sends it in the background and numbers it
then. Read it with `invoices.show` until its `invoice_status` is `sent`.

Crediting works the same way. `invoices.credit(id)` takes no payload and creates a draft credit
invoice; `invoices.credit_and_send(id, send_method: 'email')` credits and sends.

Sending needs `invoicing:admin`.

The payload of 7.x does not mean the same everywhere, and neither does the response:

- A discount `percentage` is a fraction, in the request and the response: `0.1` for 10%, where
  7.x took `10`. A value above 1 is refused, and `0.5` is now 50% instead of 0.5%.
- `attachments`, each with an `id` and a `name`, replaces `attachment_ids` and
  `attachment_mime_types`. An email send that leaves `attachments` out sends the files of your
  email template, where 7.x sent none; `attachments: []` sends none.
- An email send mails you a copy when your organization copies the emails it sends, where 7.x
  sent none. `invoices.send_invoice` takes `send_copy_to_me` to choose.
- In the response, the `total_amount_ex_vat` of a line is the total of the line, no longer the
  price of one unit, and `invoice_delivery_period` and `invoice_delivery_period_end` are named
  `delivery_period` and `delivery_period_end`.

### 4. `customers.update` replaces the customer, and `customers.delete` archives it

`customers.update` sends the customer's new state: a field the payload leaves out is cleared, or
reset to what `customers.create` gives it (`payment_term` the organization's term,
`invoice_language` `nl`, `address_country_code` `NL`, no labels). To change one field, send
back what `customers.show` returns with that field changed, leaving out `id`, `archived` and the
other fields `update` does not take. It returns the customer instead of `true`.

Three fields of a customer changed, in `create` and `update` and in what they return:

- `default_discount_percentage` is a fraction: `0.1` for 10%, where 7.x took `10`.
- `label_ids`, a list, replaces `default_label_id`.
- `payment_method_invoice` takes `pay_later`, `direct_debit` or `already_paid`; `after_pay` is
  refused.

`customers.delete` archives the customer, and still returns `true`. `customers.index` leaves
archived customers out; `customers.index(archived: true)` lists them instead.

`customers.vats` no longer returns the customer's `id` next to the `vats`.

### 5. Expenses

- `raw_total_amount` is renamed `total_amount_incl_vat`, and a cost is positive: `121.00`
  instead of `-121.00`. A credit note is negative.
- A balance booking takes a total that is never negative and the new `side` of its ledger
  account, `debit` or `credit`, instead of a total signed by that side: `500.00` with
  `side: 'debit'` instead of `-500.00`. `side` is required for a balance booking and refused for
  another type, and the response has it too.
- `expenses.update` replaces the expense, as `customers.update` replaces a customer: leaving out
  `label_ids` removes the labels. It no longer touches the receipt.
- `expenses.update` and `expenses.attach_receipt` return the expense instead of `true`.
- `expenses.attach_receipt` takes the `receipt_id` of a receipt in the inbox, uploaded through
  `POST /v5/inbox/receipts`.
- `expenses.index` renames `delivery_date_from:` and `delivery_date_till:` to
  `delivery_period_from:` and `delivery_period_till:`; the old keywords raise `ArgumentError`. It
  takes `query:` again, and the new `has_receipt:`. `expense_type` takes `asset` too.

### 6. Errors

A detail about a parameter has one of the constant keys `is_missing`, `is_invalid`,
`is_unknown` or `is_null`, and one about a rule the domain enforces has that rule in snake_case:
`not_enabled` instead of `DirectDebit::NotEnabled`. Switch on `key` and the detail keys, not on
`message`.

### 7. Smaller changes

- `ledger_accounts.index` returns the same list; the new `ledger_accounts.default_id` returns the
  account a line item without one is booked on.
- `tradenames.index` returns the same list. Its `company_name_line_2` is the second line of the
  company name, no longer a repeat of `company_name`.
- Paginated methods work as before; the page links they follow changed underneath.

## 6.x to 7.0

Every request now goes to the `/v3` API. Jortt is discontinuing the unversioned and `/v1`
endpoints that 5.x and 6.x used.

The new paths are internal to the gem, so the calls you already make keep working. Three data
formats changed, and those do need attention. Sending an old field name fails loudly — the API
rejects the request and the gem raises `Jortt::Client::JorttError`. Reading an old key fails
silently: the key is absent, so you get `nil`. Search your code for the old names before
upgrading.

### At a glance

| | 6.x | 7.0 |
| --- | --- | --- |
| Money object | `{value: "12.34", currency: "EUR"}` | `{amount: "12.34", currency: "EUR"}` |
| Line item units | `units: 4` | `quantity: "4"` |
| Line item unit price | `amount_per_unit: {value:, currency:}` | `amount: {amount:, currency:}` |
| Line item VAT | `vat: 21.0` | `vat: {value: "0.21", category: nil}` |
| Line item total (response) | `total_amount_excl_vat` | `total_amount_ex_vat` |
| Invoice identifier | `invoice_id` | `id` |
| Invoice customer | nested `recipient` object | flat `customer_*` fields |
| Customer VAT rates | `customers.vat_percentages` | `customers.vats` |
| Expense free-text search | `expenses.index(query:)` | removed |

### 1. Money objects use `amount` instead of `value`

Every amount, in both requests and responses, keys on `amount`:

```ruby
# 6.x
invoice.dig('invoice_due_amount', 'value')

# 7.0
invoice.dig('invoice_due_amount', 'amount')
```

On an invoice this applies to `invoice_total`, `invoice_total_incl_vat`, `invoice_due_amount`
and every line item amount.

Note the asymmetry, because it is easy to get wrong: **money** objects key on `amount`, but
**VAT** objects key on `value`. A line item therefore reads
`{amount: {amount: "499.00", currency: "EUR"}, vat: {value: "0.21", category: nil}}`.

### 2. VAT is a fraction, not a percentage

Wherever a VAT rate appears — invoice line items, expense VAT line items, customer VAT rates —
it is now an object whose `value` is a string fraction:

| percentage (6.x) | fraction (7.0) |
| --- | --- |
| `21.0` | `"0.21"` |
| `9.0` | `"0.09"` |
| `0.0` | `"0.00"` |

Divide by 100 and format as a string. A stray `21.0` is rejected by the API rather than
interpreted as 2100%.

### 3. Invoice line items

These changes apply to `invoices.create` and to the line items returned by `invoices.index` and
`invoices.show`:

| 6.x | 7.0 |
| --- | --- |
| `units: 4` | `quantity: "4"` |
| `amount_per_unit: {value:, currency:}` | `amount: {amount:, currency:}` |
| `vat: 21.0` | `vat: {value: "0.21", category: nil}` |
| `total_amount_excl_vat: {value:, currency:}` | `total_amount_ex_vat: {amount:, currency:}` |

`description`, `quantity`, `amount` and `vat` are required when creating an invoice.
`total_amount_ex_vat` appears in responses only. Every number in a line item is a string.

```ruby
# 6.x
{description: "Your product", units: 4, amount_per_unit: {value: "499.00", currency: "EUR"}, vat: 21.0}

# 7.0
{
  description: "Your product",
  quantity: "4",
  amount: {amount: "499.00", currency: "EUR"},
  vat: {value: "0.21", category: nil}
}
```

### 4. Invoice responses are flat

`invoices.show` and `invoices.index` no longer nest the customer in a `recipient` object, and
the identifier is `id` rather than `invoice_id`. The customer fields are flat and carry a
`customer_` prefix:

```ruby
# 6.x
invoice['invoice_id']
invoice.dig('recipient', 'company_name')
invoice.dig('recipient', 'address', 'postal_code')
invoice.dig('recipient', 'address', 'country', 'code')

# 7.0
invoice['id']
invoice['customer_company_name']
invoice['customer_address_postal_code']
invoice['customer_address_country_code']
```

This one is silent: `invoice['recipient']` simply returns `nil`, so a missed call site surfaces
as a `NoMethodError` on `nil` further downstream.

### 5. Customer VAT rates: `vat_percentages` becomes `vats`

The endpoint no longer returns named rates. It returns a list, and each `value` is a fraction:

```ruby
# 6.x
jortt.customers.vat_percentages(id)
# => {"id" => "...", "vat_percentages" => {"standard_rate" => "21.0", "reduced_rate" => ["9.0", "0.0"]}}

# 7.0
jortt.customers.vats(id)
# => {"id" => "...", "vats" => [{"value" => "0.21", "category" => nil}, ...]}
```

`customers.vat_percentages` remains as a deprecated alias for `customers.vats`, so existing
calls keep working — but the response shape changed either way, so the code reading the result
still needs updating.

### 6. `expenses.index` no longer accepts `query:`

The `/v3` expenses endpoint dropped free-text search. Passing `query:` now raises
`ArgumentError: unknown keyword: :query`. Filter by date range or `expense_type` instead.

### 7. `Jortt::Client::DEFAULT_SCOPE` is public

The default scope list is now a constant, which makes it easier to request an extra scope
without restating the whole list:

```ruby
Jortt.client(id, secret, scope: "#{Jortt::Client::DEFAULT_SCOPE} expenses:write")
```
