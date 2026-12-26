module Garmin
  class ConnectionCheck
    def initialize(api_key:, output:)
      @api_key = api_key
      @output = output
    end

    def call
      api_key_problem = FailureMessage.for_api_key(@api_key)
      return failure(api_key_problem) if api_key_problem

      activity_types = Client.new(api_key: @api_key).activity_types
      @output.puts "Garmin connection OK: #{activity_types.size} activity types"
      0
    rescue *FailureMessage::ERRORS => error
      failure(FailureMessage.for(error))
    end

    private

    def failure(message)
      @output.puts message
      1
    end
  end
end
