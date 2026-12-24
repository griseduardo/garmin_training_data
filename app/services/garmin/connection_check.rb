module Garmin
  class ConnectionCheck
    def initialize(api_key:, output:)
      @api_key = api_key
      @output = output
    end

    def call
      activity_types = Client.new(api_key: @api_key).activity_types
      @output.puts "Garmin connection OK: #{activity_types.size} activity types"
      0
    end
  end
end
