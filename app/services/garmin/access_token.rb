require "base64"

module Garmin
  class AccessToken
    REFRESH_WINDOW = 1.hour
    JWT_FORMAT = /\A[\w-]+\.([\w-]+)\.[\w-]+\z/

    attr_reader :value, :expires_at

    def initialize(value)
      @value = value
      @expires_at = Time.zone.at(expiration_claim)
    end

    def unexpired?
      expires_at.future?
    end

    def reusable_until
      expires_at - REFRESH_WINDOW
    end

    def reusable?
      reusable_until.future?
    end

    private

    def expiration_claim
      expiration = decoded_payload["exp"]
      raise Client::InvalidTokenError unless expiration.is_a?(Numeric)

      expiration
    end

    def decoded_payload
      encoded_payload = value[JWT_FORMAT, 1]
      raise Client::InvalidTokenError if encoded_payload.nil?

      payload = JSON.parse(Base64.urlsafe_decode64(encoded_payload))
      raise Client::InvalidTokenError unless payload.is_a?(Hash)

      payload
    rescue ArgumentError, JSON::ParserError
      raise Client::InvalidTokenError
    end
  end
end
