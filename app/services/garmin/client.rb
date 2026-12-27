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
    class InvalidTokenError < StandardError; end
    class RejectedFilterError < StandardError; end

    class RequestError < HttpError
      attr_reader :resource

      def initialize(status, resource)
        @resource = resource
        super(status)
      end
    end

    LINE_BREAK = /[\r\n]/

    BASE_URL = "https://personal.connectapi.garmin.com".freeze
    TOKEN_PATH = "/personalapitoken-service/personal-api/personal-api-key/token".freeze
    ACTIVITY_TYPES_PATH = "/activity-service/activity/activityTypes/simple".freeze
    ACTIVITIES_PATH = "/activitylist-service/activities/search/activities".freeze
    TIMEOUT_SECONDS = 30
    UNAUTHORIZED = 401
    BAD_REQUEST = 400

    def initialize(api_key:)
      @api_key = api_key
    end

    def activity_types
      parse_array(authorized_get(ACTIVITY_TYPES_PATH), "activity types")
    end

    def activities(filters, start:, limit:)
      response = authorized_get("#{ACTIVITIES_PATH}?#{filters.merge(start: start, limit: limit).to_query}")
      raise RejectedFilterError if response.status == BAD_REQUEST

      parse_array(response, "activities")
    end

    private

    def authorized_get(path)
      cached_token = cached_access_token
      if cached_token
        response = get_with_token(path, cached_token)
        return response unless response.status == UNAUTHORIZED
      end
      get_with_new_token(path)
    end

    def get_with_new_token(path)
      Rails.cache.delete(cache_key)
      response = get_with_token(path, new_access_token)
      Rails.cache.delete(cache_key) if response.status == UNAUTHORIZED
      response
    end

    def get_with_token(path, token)
      connection.get(path, nil, "Authorization" => "Bearer #{token}", "Accept" => "application/json")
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

    def parse_array(response, resource)
      raise RequestError.new(response.status, resource) unless response.status == 200

      elements = JSON.parse(response.body)
      raise RequestError.new(response.status, resource) unless elements.is_a?(Array)

      elements
    rescue JSON::ParserError
      raise RequestError.new(response.status, resource)
    end

    def connection
      @connection ||= Faraday.new(url: BASE_URL, request: { open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS })
    end
  end
end
