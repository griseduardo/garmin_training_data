module Garmin
  class Client
    class HttpError < StandardError
      attr_reader :status

      def initialize(status)
        @status = status
        super("HTTP #{status}")
      end
    end

    class AuthenticationError < HttpError; end
    class RequestError < HttpError; end
    class InvalidTokenError < StandardError; end

    LINE_BREAK = /[\r\n]/

    BASE_URL = "https://personal.connectapi.garmin.com".freeze
    TOKEN_PATH = "/personalapitoken-service/personal-api/personal-api-key/token".freeze
    ACTIVITY_TYPES_PATH = "/activity-service/activity/activityTypes/simple".freeze
    TIMEOUT_SECONDS = 30

    def initialize(api_key:)
      @api_key = api_key
    end

    def activity_types
      response = connection.get(ACTIVITY_TYPES_PATH, nil, "Authorization" => "Bearer #{access_token}", "Accept" => "application/json")
      raise RequestError, response.status unless response.status == 200

      parse_array(response)
    end

    private

    def access_token
      cached_access_token || new_access_token
    end

    def cached_access_token
      cached_value = Rails.cache.read(cache_key)
      cached_value if cached_value && AccessToken.new(cached_value).reusable?
    end

    def new_access_token
      token = AccessToken.new(request_token)
      raise InvalidTokenError unless token.unexpired?

      Rails.cache.write(cache_key, token.value, expires_at: token.reusable_until) if token.reusable?
      token.value
    end

    def request_token
      response = connection.post(TOKEN_PATH, nil, "Authorization" => "ApiKey #{@api_key}")
      raise AuthenticationError, response.status unless response.success?

      response.body.to_s.strip
    end

    def cache_key
      "garmin/access_token/#{Digest::SHA256.hexdigest(@api_key)}"
    end

    def parse_array(response)
      activity_types = JSON.parse(response.body)
      raise RequestError, response.status unless activity_types.is_a?(Array)

      activity_types
    rescue JSON::ParserError
      raise RequestError, response.status
    end

    def connection
      @connection ||= Faraday.new(url: BASE_URL, request: { open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS })
    end
  end
end
