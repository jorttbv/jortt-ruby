# frozen_string_literal: true

require 'spec_helper'

describe Jortt::Client::Invoices, :vcr do
  let(:client) { jortt_client }
  # Sending needs invoicing:admin, which the default scope leaves out.
  let(:sending_client) { jortt_client(scope: 'invoicing:admin') }
  # 4 x 499.00 at 21% VAT: 2415.16 due.
  let(:line_items) do
    [
      {
        description: 'Your product',
        quantity: '4',
        amount: {
          value: '499.00',
          currency: 'EUR',
        },
        vat: {
          value: '0.21',
        },
      },
    ]
  end

  # A customer and a sent invoice of the spec's own, so it needs nothing in the administration.
  # The customer is archived afterwards; Jortt keeps a sent invoice.
  shared_context 'with a sent invoice' do
    let(:customer_id) { client.customers.create(is_private: true, customer_name: 'Vault Dweller').fetch('id') }
    let(:sent_invoice) do
      id = sending_client.invoices.create_and_send(
        customer_id: customer_id, send_method: 'self', line_items: line_items,
      ).fetch('id')
      numbered_invoice(client, id)
    end
    after { client.customers.delete(customer_id) }
  end

  describe '#index' do
    context 'pagination', vcr: false do
      subject { client.invoices.index }

      before do
        VCR.turn_off!

        stub_request(:any, "#{jortt_oauth_provider_url}/token")
          .to_return(
            headers: {content_type: 'application/json'},
            body: {access_token: 'abc'}.to_json,
          )

        stub_request(:get, "#{jortt_site_url}/v5/invoices?page=1")
          .to_return(
            headers: {content_type: 'application/json'},
            body: {
              'data': [{id: 1}, {id: 2}],
              _links: {previous: 0, self: 1, next: 2},
            }.to_json,
          )

        stub_request(:get, "#{jortt_site_url}/v5/invoices?page=2")
          .to_return(
            headers: {content_type: 'application/json'},
            body: {
              data: [{id: 3}, {id: 4}],
              _links: {previous: 1, self: 2, next: 3},
            }.to_json,
          )

        stub_request(:get, "#{jortt_site_url}/v5/invoices?page=3")
          .to_return(
            headers: {content_type: 'application/json'},
            body: {
              data: [{id: 5}],
              _links: {previous: 2, self: 3, next: 0},
            }.to_json,
          )
      end

      after { VCR.turn_on! }

      it 'returns the first page' do
        expect(subject.first.fetch('id')).to eq(1)
      end

      it 'seamlessly returns results from the other pages' do
        expect(subject.to_a.count).to eq(5)
      end

      it 'starts again at the first page when enumerated a second time' do
        subject.to_a

        expect(subject.to_a.count).to eq(5)
      end
    end

    context 'invoice_status' do
      include_context 'with a sent invoice'
      before { sent_invoice }
      subject { client.invoices.index(invoice_status: 'sent') }

      it 'returns those invoices' do
        expect(subject.first(10)).to all(include('invoice_status' => 'sent'))
      end
    end

    context 'query' do
      include_context 'with a sent invoice'
      before { sent_invoice }
      subject { client.invoices.index(query: 'Vault Dweller') }

      it 'returns the queried invoices' do
        invoice = subject.find { |found| found.fetch('id') == sent_invoice.fetch('id') }
        expect(invoice.dig('invoice_due_amount', 'value')).to eq('2415.16')
      end
    end
  end

  describe '#create' do
    let(:customer_id) { client.customers.create(is_private: true, customer_name: 'John Doe').fetch('id') }
    let(:params) { {customer_id: customer_id, line_items: line_items} }
    after { client.customers.delete(customer_id) }

    subject { client.invoices.create(params) }

    it 'creates a draft invoice' do
      expect(subject.fetch('id').length).to eq(36)
      expect(subject.fetch('invoice_status')).to eq('draft')
    end

    it 'sends invoice content in HTTP request body' do
      subject
      expect(WebMock).to have_requested(:post, "#{jortt_site_url}/v5/invoices").with(body: params)
    end
  end

  describe '#create_and_send' do
    let(:customer_id) { client.customers.create(is_private: true, customer_name: 'John Doe').fetch('id') }
    let(:params) { {customer_id: customer_id, send_method: 'self', line_items: line_items} }
    after { client.customers.delete(customer_id) }

    subject { sending_client.invoices.create_and_send(params) }

    it 'creates the invoice and sends it' do
      expect(subject.fetch('id').length).to eq(36)
      expect(WebMock).to have_requested(:post, "#{jortt_site_url}/v5/invoices/send").with(body: params)
    end
  end

  describe '#send_invoice' do
    let(:customer_id) { client.customers.create(is_private: true, customer_name: 'John Doe').fetch('id') }
    let(:draft) { client.invoices.create(customer_id: customer_id, line_items: line_items) }
    after { client.customers.delete(customer_id) }

    subject { sending_client.invoices.send_invoice(draft.fetch('id'), send_method: 'self') }

    it 'sends the draft' do
      expect(subject.fetch('id')).to eq(draft.fetch('id'))
      expect(subject.fetch('invoice_status')).to eq('sent')
    end
  end

  describe '#show' do
    include_context 'with a sent invoice'
    subject { client.invoices.show(sent_invoice.fetch('id')) }

    it 'returns the invoice' do
      expect(subject).to include('customer_id' => customer_id, 'invoice_status' => 'sent')
      expect(subject.dig('invoice_due_amount', 'value')).to eq('2415.16')
    end
  end

  describe '#download' do
    include_context 'with a sent invoice'
    subject { client.invoices.download(sent_invoice.fetch('id')) }

    # The storage host belongs to Jortt's infrastructure, not to this client, and differs per
    # environment the cassettes are recorded against. Assert the shape instead.
    it 'returns the invoice download link' do
      expect(subject.fetch('download_location')).to match(%r{\Ahttps?://})
      expect(subject.fetch('download_location')).to include('.pdf')
    end
  end

  describe '#credit' do
    include_context 'with a sent invoice'
    let(:uuid) { sent_invoice.fetch('id') }
    subject { client.invoices.credit(uuid) }

    it 'creates a draft credit invoice' do
      expect(subject.fetch('credited_invoice_id')).to eq(uuid)
      expect(subject.fetch('invoice_status')).to eq('draft')
    end
  end

  describe '#credit_and_send' do
    include_context 'with a sent invoice'
    let(:uuid) { sent_invoice.fetch('id') }
    subject { sending_client.invoices.credit_and_send(uuid, send_method: 'self') }

    it 'credits the invoice and sends the credit invoice' do
      expect(subject.fetch('credited_invoice_id')).to eq(uuid)
      expect(WebMock).to have_requested(:post, "#{jortt_site_url}/v5/invoices/#{uuid}/credit/send")
        .with(body: {send_method: 'self'})
    end
  end
end
