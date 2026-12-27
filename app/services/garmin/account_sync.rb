module Garmin
  class AccountSync
    class Failure < StandardError; end

    ACTIVITY_TYPES_INVALID = "Garmin activity types response is invalid".freeze
    ACTIVITIES_INVALID = "Garmin activities response is invalid".freeze
    FILTER_REJECTED = "Garmin rejected the activity type or subtype".freeze

    def initialize(api_key:, output:)
      @api_key = api_key
      @output = output
    end

    def call
      api_key_problem = FailureMessage.for_api_key(@api_key)
      raise Failure, api_key_problem if api_key_problem

      sync_activity_types
      sync_activities
      0
    rescue Failure => failure
      @output.puts failure.message
      1
    end

    private

    def client
      @client ||= Client.new(api_key: @api_key)
    end

    def sync_activity_types
      synced = reporting_failures { ActivityTypesSync.new(client: client).call }
      @output.puts "Activity types synced: #{synced}"
    end

    def sync_activities
      counts = reporting_failures { ActivitiesSync.new(client: client, activity_type: nil, activity_sub_type: nil).call }
      @output.puts "Activities: found #{counts[:found]}, created #{counts[:created]}, updated #{counts[:updated]}"
    end

    def reporting_failures
      yield
    rescue *FailureMessage::ERRORS => error
      raise Failure, FailureMessage.for(error)
    rescue ActivityTypesSync::InvalidResponseError
      raise Failure, ACTIVITY_TYPES_INVALID
    rescue ActivitiesSync::InvalidResponseError
      raise Failure, ACTIVITIES_INVALID
    rescue Client::RejectedFilterError
      raise Failure, FILTER_REJECTED
    rescue ActivitiesSync::UnrecordedActivityTypeError => error
      raise Failure, error.message
    end
  end
end
