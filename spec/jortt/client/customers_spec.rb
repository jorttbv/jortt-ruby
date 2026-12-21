# frozen_string_literal: true

require 'spec_helper'

describe Jortt::Client::Customers, :vcr do
  let(:client) { jortt_client }

  let(:params) do
    {
      is_private: false,
      customer_name: 'Nuka-Cola Corporation',
      address_street: 'Vault 11',
      address_postal_code: '1111AA',
      address_city: 'Mojave Wasteland',
    }
  end

  # Dutch, so #vats knows what Jortt charges her.
  let!(:jane) { client.customers.create(is_private: true, customer_name: 'Jane Doe', address_country_code: 'NL')['id'] }
  let!(:john) { client.customers.create(is_private: true, customer_name: 'John Doe')['id'] }

  after do
    client.customers.delete(jane)
    client.customers.delete(john)
  end

  describe '#index' do
    let!(:search_target) { client.customers.create(is_private: true, customer_name: 'Search target')['id'] }
    after { client.customers.delete(search_target) }

    context 'without params' do
      subject { client.customers.index.to_a }

      it 'returns customers' do
        names = subject.map { |customer| customer['customer_name'] }
        expect(names).to include('Jane Doe', 'John Doe', 'Search target')
      end
    end

    context 'query' do
      subject { client.customers.index(query: 'Search target').to_a }

      it 'returns the queried customers' do
        expect(subject.map { |customer| customer['id'] }).to include(search_target)
        expect(subject).to all(include('customer_name' => 'Search target'))
      end
    end
  end

  describe '#show' do
    subject { client.customers.show(jane) }

    it 'returns the customer' do
      expect(subject['customer_name']).to eq('Jane Doe')
    end
  end

  describe '#create' do
    context 'valid payload' do
      subject { client.customers.create(params) }
      after { client.customers.delete(subject['id']) }

      it 'creates the customer' do
        uuid_length = 36
        expect(subject['id'].length).to eq(uuid_length)
      end

      it 'sends customer parameters in HTTP request body' do
        subject
        expect(WebMock).to have_requested(:post, "#{jortt_site_url}/v5/customers").with(body: params)
      end
    end

    context 'faulty payload' do
      subject { client.customers.create({}) }

      it 'shows a nice error' do
        expect { subject }.to raise_error(Jortt::Client::Error)
      end
    end
  end

  describe '#update' do
    let(:uuid) { client.customers.create(params).fetch('id') }
    subject { client.customers.update(uuid, params.merge(address_extra_information: 'Extra...')) }
    after { client.customers.delete(uuid) }

    it 'replaces the customer and returns it' do
      expect(subject).to include('id' => uuid, 'address_extra_information' => 'Extra...')
    end
  end

  describe '#delete' do
    let(:uuid) { client.customers.create(params).fetch('id') }
    subject { client.customers.delete(uuid) }

    it 'archives the customer' do
      expect(subject).to eq(true)
      expect(client.customers.show(uuid)).to include('archived' => true)
    end
  end

  describe '#direct_debit_mandate' do
    subject { client.customers.direct_debit_mandate(jane) }

    it 'sends direct debit mandate to the customer or responds with an error when not possible' do
      subject
    rescue Jortt::Client::Error => e
      expect(e.details.first['key']).to eq('not_enabled')
    end
  end

  describe '#vats' do
    subject { client.customers.vats(jane) }

    # The exempt and margin rates on top depend on the administration's settings.
    it 'returns the vats' do
      expect(subject.fetch('vats')).to include(
        {'value' => '0.21', 'category' => nil},
        {'value' => '0.09', 'category' => nil},
      )
    end
  end
end

# Kept out of the :vcr describe above on purpose: its let! blocks create and delete customers
# for every example, and this one needs no HTTP at all.
describe Jortt::Client::Customers do
  # 7.0 renamed this method and UPGRADING.md promises the old name keeps working. The alias
  # resolves to the very method #vats exercises, so this is a complete proof of the promise
  # without a second round trip to the same endpoint.
  it 'still exposes vats under its former name' do
    expect(described_class.instance_method(:vat_percentages).original_name).to eq(:vats)
  end
end
