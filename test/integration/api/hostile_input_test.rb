require "test_helper"

# Ningún dato de entrada, por raro que sea, debe terminar en un error 500.
class HostileInputTest < ActionDispatch::IntegrationTest
  VALUES = [
    nil, "", " ", "\u0000", "a\u0000b", "x" * 5_000, -1, 0, 1e20, "1e400", "NaN", 10**20, true, [], [ 1 ], {},
    { "a" => 1 }, "2026-02-31", "31/12/2026", "😀"
  ].freeze
  QUERIES = [ "=%00", "='", "[]=1", "[a]=1", "=%FF", "=-1", "=0", "=99999999999999999999" ].freeze

  setup do
    @obligation = Obligation.delinquent.first
    @total = @obligation.minimum_agreement_amount.ceil
    @due_on = business_day_after(Date.current, days: 5)
  end

  test "la API responde con un error claro a cada campo inválido" do
    activity = { obligation_number: @obligation.number, channel: "call", outcome: "promise_to_pay", notes: "n",
                 promise_date: 3.days.from_now.to_date.iso8601, promise_amount: 1_000, occurred_at: Time.current.iso8601 }
    row = { number: 1, due_on: @due_on.iso8601, amount: @total }
    agreement = { obligation_number: @obligation.number, reference: "R-1", total_amount: @total, notes: "n", installments: [ row ] }

    each_mutation(activity) { |body, label| assert_handled("gestión #{label}") { api_post "collection_activities", body } }
    each_mutation(agreement) { |body, label| assert_handled("acuerdo #{label}") { api_post "payment_agreements", body } }
    each_mutation(row) do |mutated, label|
      assert_handled("cuota #{label}") { api_post "payment_agreements", agreement.merge(installments: [ mutated ]) }
    end
  end

  test "la API tolera filtros y páginas inválidos" do
    %w[clients obligations].product(%w[q page per_page status bucket], QUERIES) do |resource, key, value|
      assert_handled("#{resource} #{key}#{value}") { get "/api/v1/#{resource}?#{key}#{value}", headers: api_headers }
    end
  end

  test "dos cuotas con el mismo número se explican" do
    later = business_day_after(@due_on, days: 20)
    installments = [ { number: 1, due_on: @due_on.iso8601, amount: @total - 1_000 }, { number: 1, due_on: later.iso8601, amount: 1_000 } ]

    api_post "payment_agreements", { obligation_number: @obligation.number, total_amount: @total, installments: }

    assert_response :unprocessable_entity
    assert_match "números repetidos", json.dig("error", "details", "installments").first
  end

  test "las pantallas toleran parámetros inválidos" do
    sign_in_as(users.first)
    %w[/clients /obligations /payment_agreements].product(%w[q page status bucket], QUERIES) do |path, key, value|
      assert_handled("#{path} #{key}#{value}") { get "#{path}?#{key}#{value}" }
    end
    VALUES.each do |value|
      [ { plan_count: value }, { plan_first_due_on: value }, { payment_agreement: { total_amount: value } } ].each do |params|
        assert_handled("plan #{params.keys.first}=#{value.inspect.first(20)}") do
          post plan_obligation_payment_agreements_path(@obligation), params:, as: :turbo_stream
        end
      end
    end
    each_mutation({ document_number: "9900000001", full_name: "Ana Prueba", city: "Cali", segment: "masivo", email: nil, phone: nil }) do |body, label|
      assert_handled("cliente #{label}") { post clients_path, params: { client: body } }
    end
  end

  private
    def api_post(resource, body)
      post "/api/v1/#{resource}", params: body, headers: api_headers, as: :json
    end

    def each_mutation(valid)
      valid.each_key { |key| VALUES.each { |value| yield valid.merge(key => value), "#{key}=#{value.inspect.first(20)}" } }
    end

    # Cada intento se deshace para que uno válido no cambie el resultado del siguiente.
    def assert_handled(label)
      ActiveRecord::Base.transaction(requires_new: true) do
        yield
        assert_operator response.status, :<, 500, label
        raise ActiveRecord::Rollback
      end
    end
end
