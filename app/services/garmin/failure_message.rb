module Garmin
  module FailureMessage
    ERRORS = [ Client::RequestError, Client::InvalidTokenError, Client::AuthenticationError, Faraday::Error ].freeze

    def self.for_api_key(api_key)
      return "GARMIN_API_KEY is not set" if api_key.blank?

      "GARMIN_API_KEY is invalid" if api_key.match?(Client::LINE_BREAK)
    end

    def self.for(error)
      case error
      when Client::RequestError then "Garmin #{error.resource} request failed: HTTP #{error.status}"
      when Client::InvalidTokenError then "Garmin authentication failed: invalid token"
      when Client::AuthenticationError then "Garmin authentication failed: HTTP #{error.status}"
      when Faraday::Error then "Garmin request failed: #{error.class.name}"
      end
    end
  end
end
