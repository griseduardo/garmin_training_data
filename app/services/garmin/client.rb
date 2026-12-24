require "net/http"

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

    BASE_URL = "https://personal.connectapi.garmin.com".freeze
    TOKEN_PATH = "/personalapitoken-service/personal-api/personal-api-key/token".freeze
    ACTIVITY_TYPES_PATH = "/activity-service/activity/activityTypes/simple".freeze
    TIMEOUT_SECONDS = 30

    def initialize(api_key:)
      @api_key = api_key
    end

    def activity_types
      response = perform(Net::HTTP::Get.new(url(ACTIVITY_TYPES_PATH), "Authorization" => "Bearer #{access_token}", "Accept" => "application/json"))
      raise RequestError, response.code.to_i unless response.code == "200"

      parse_array(response)
    end

    private

    def access_token
      response = perform(Net::HTTP::Post.new(url(TOKEN_PATH), "Authorization" => "ApiKey #{@api_key}"))
      raise AuthenticationError, response.code.to_i unless response.is_a?(Net::HTTPSuccess)

      response.body.strip
    end

    def parse_array(response)
      activity_types = JSON.parse(response.body)
      raise RequestError, response.code.to_i unless activity_types.is_a?(Array)

      activity_types
    rescue JSON::ParserError
      raise RequestError, response.code.to_i
    end

    def url(path)
      URI("#{BASE_URL}#{path}")
    end

    def perform(request)
      Net::HTTP.start(request.uri.host, request.uri.port, use_ssl: true, open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS) do |http|
        http.request(request)
      end
    end
  end
end
