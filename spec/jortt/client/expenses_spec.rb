# frozen_string_literal: true

require 'spec_helper'

describe Jortt::Client::Expenses do
  let(:client) { jortt_client }
  let(:id) { '9afcd96e-caf8-40a1-96c9-1af16d0bc804' }
  let(:payload) do
    {
      description: 'Office equipment',
      ledger_account_id: '05ba2a61-a0cc-4736-9000-89fb361e85c8',
      expense_type: 'cost',
      vat_date: '2026-01-15',
      delivery_period: '2026-01-01',
      vat_type: 'btw_type_leverancier_uit_nl',
      total_amount_incl_vat: {value: '121.00', currency: 'EUR'},
      vat_line_items: [
        {
          vat: {value: '0.21'},
          vat_amount: {value: '21.00', currency: 'EUR'},
        },
      ],
    }
  end

  before do
    VCR.turn_off!

    stub_request(:any, "#{jortt_oauth_provider_url}/token")
      .to_return(
        headers: {content_type: 'application/json'},
        body: {access_token: 'abc'}.to_json,
      )
  end

  after { VCR.turn_on! }

  describe '#index' do
    before do
      stub_request(
        :get,
        "#{jortt_site_url}/v5/expenses?page=1&vat_date_from=2026-01-01&vat_date_till=2026-03-31",
      ).to_return(
        headers: {content_type: 'application/json'},
        body: {
          data: [{id: 1}, {id: 2}],
          _links: {previous: 0, self: 1, next: 2},
        }.to_json,
      )

      stub_request(
        :get,
        "#{jortt_site_url}/v5/expenses?page=2&vat_date_from=2026-01-01&vat_date_till=2026-03-31",
      ).to_return(
        headers: {content_type: 'application/json'},
        body: {
          data: [{id: 3}],
          _links: {previous: 1, self: 2, next: 0},
        }.to_json,
      )
    end

    subject do
      client.expenses.index(
        vat_date_from: '2026-01-01',
        vat_date_till: '2026-03-31',
      )
    end

    it 'paginates through all pages' do
      expect(subject.to_a.count).to eq(3)
    end

    it 'omits parameters that are nil' do
      stub_request(:get, "#{jortt_site_url}/v5/expenses?page=1")
        .to_return(
          headers: {content_type: 'application/json'},
          body: {data: [], _links: {previous: 0, self: 1, next: 0}}.to_json,
        )

      client.expenses.index.to_a

      expect(WebMock).to have_requested(:get, "#{jortt_site_url}/v5/expenses?page=1")
    end

    it 'filters by delivery period, receipt and text' do
      url = "#{jortt_site_url}/v5/expenses?delivery_period_from=2026-01-01&delivery_period_till=2026-03-31" \
            '&has_receipt=false&page=1&query=Office'
      stub_request(:get, url)
        .to_return(
          headers: {content_type: 'application/json'},
          body: {data: [], _links: {previous: 0, self: 1, next: 0}}.to_json,
        )

      client.expenses.index(
        delivery_period_from: '2026-01-01',
        delivery_period_till: '2026-03-31',
        has_receipt: false,
        query: 'Office',
      ).to_a

      expect(WebMock).to have_requested(:get, url)
    end
  end

  describe '#show' do
    before do
      stub_request(:get, "#{jortt_site_url}/v5/expenses/#{id}")
        .to_return(
          headers: {content_type: 'application/json'},
          body: {data: {id: id, description: 'Office equipment'}}.to_json,
        )
    end

    it 'returns the expense' do
      expect(client.expenses.show(id)).to include('description' => 'Office equipment')
    end
  end

  describe '#create' do
    before do
      stub_request(:post, "#{jortt_site_url}/v5/expenses")
        .to_return(
          status: 201,
          headers: {content_type: 'application/json'},
          body: {data: {id: id, description: 'Office equipment'}}.to_json,
        )
    end

    it 'POSTs the payload as JSON and returns the expense' do
      expect(client.expenses.create(payload)).to include('id' => id)

      expect(WebMock).to have_requested(:post, "#{jortt_site_url}/v5/expenses")
        .with(
          body: payload.to_json,
          headers: {'Content-Type' => 'application/json'},
        )
    end
  end

  describe '#update' do
    before do
      stub_request(:put, "#{jortt_site_url}/v5/expenses/#{id}")
        .to_return(
          headers: {content_type: 'application/json'},
          body: {data: {id: id, description: 'Office equipment'}}.to_json,
        )
    end

    it 'PUTs the expense and returns it' do
      expect(client.expenses.update(id, payload)).to include('id' => id)

      expect(WebMock).to have_requested(:put, "#{jortt_site_url}/v5/expenses/#{id}")
        .with(body: payload.to_json)
    end
  end

  describe '#attach_receipt' do
    let(:receipt) { {receipt_id: '1aa9cd93-aa14-4184-ba01-1fa2776d2e2d'} }

    before do
      stub_request(:post, "#{jortt_site_url}/v5/expenses/#{id}/receipt")
        .to_return(
          headers: {content_type: 'application/json'},
          body: {data: {id: id, receipt_id: receipt[:receipt_id]}}.to_json,
        )
    end

    it 'POSTs to the receipt endpoint and returns the expense' do
      expect(client.expenses.attach_receipt(id, receipt)).to include('receipt_id' => receipt[:receipt_id])

      expect(WebMock).to have_requested(:post, "#{jortt_site_url}/v5/expenses/#{id}/receipt")
        .with(body: receipt.to_json)
    end

    context 'when the receipt is already attached to another expense' do
      before do
        stub_request(:post, "#{jortt_site_url}/v5/expenses/#{id}/receipt")
          .to_return(
            status: 422,
            headers: {content_type: 'application/json'},
            body: {
              error: {
                code: 422,
                key: 'operation.invalid',
                message: 'The operation could not be executed on the resource.',
                details: [{key: 'receipt_already_attached', message: 'is already attached', param: nil}],
              },
            }.to_json,
          )
      end

      it 'raises JorttError' do
        expect { client.expenses.attach_receipt(id, receipt) }.to raise_error do |error|
          expect(error).to be_an_instance_of(Jortt::Client::JorttError)
          expect(error).to have_attributes(
            code: 422,
            key: 'operation.invalid',
            details: [{'key' => 'receipt_already_attached', 'message' => 'is already attached', 'param' => nil}],
          )
        end
      end
    end
  end
end
