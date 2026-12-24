module Garmin
  class Client
    BASE_URL = "https://personal.connectapi.garmin.com".freeze
    TOKEN_PATH = "/personalapitoken-service/personal-api/personal-api-key/token".freeze
    ACTIVITY_TYPES_PATH = "/activity-service/activity/activityTypes/simple".freeze

    def initialize(api_key:)
      @api_key = api_key
    end

    def activity_types
      response = perform(Net::HTTP::Get.new(url(ACTIVITY_TYPES_PATH), "Authorization" => "Bearer #{access_token}", "Accept" => "application/json"))
      JSON.parse(response.body)
    end

    private

    def access_token
      perform(Net::HTTP::Post.new(url(TOKEN_PATH), "Authorization" => "ApiKey #{@api_key}")).body.strip
    end

    def url(path)
      URI("#{BASE_URL}#{path}")
    end

    def perform(request)
      Net::HTTP.start(request.uri.host, request.uri.port, use_ssl: true) { |http| http.request(request) }
    end
  end
end
