# PostgreSQL no admite el byte nulo en textos: sin este filtro, un parámetro que lo traiga termina
# en un error 500. Cada controlador base define cómo responder con +reject_null_bytes+.
module NullByteGuard
  extend ActiveSupport::Concern

  included do
    before_action :reject_null_bytes, if: -> { null_byte?(params.to_unsafe_h) }
  end

  private
    def null_byte?(value)
      case value
      when String then value.include?("\0")
      when Hash then value.any? { |key, item| null_byte?(key) || null_byte?(item) }
      when Array then value.any? { |item| null_byte?(item) }
      else false
      end
    end
end
