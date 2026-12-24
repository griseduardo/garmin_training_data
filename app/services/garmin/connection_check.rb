module Garmin
  class ConnectionCheck
    NETWORK_ERRORS = [ Timeout::Error, SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError ].freeze

    def initialize(api_key:, output:)
      @api_key = api_key
      @output = output
    end

    def call
      return failure("GARMIN_API_KEY is not set") if @api_key.blank?
      return failure("GARMIN_API_KEY is invalid") if @api_key.match?(Client::LINE_BREAK)

      activity_types = Client.new(api_key: @api_key).activity_types
      @output.puts "Garmin connection OK: #{activity_types.size} activity types"
      0
    rescue Client::RequestError => error
      failure("Garmin activity types request failed: HTTP #{error.status}")
    rescue Client::InvalidTokenError
      failure("Garmin authentication failed: invalid token")
    rescue Client::AuthenticationError => error
      failure("Garmin authentication failed: HTTP #{error.status}")
    rescue *NETWORK_ERRORS => error
      failure("Garmin request failed: #{error.class.name}")
    end

    private

    def failure(message)
      @output.puts message
      1
    end
  end
end
