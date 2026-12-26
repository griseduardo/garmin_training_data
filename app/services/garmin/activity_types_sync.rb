module Garmin
  class ActivityTypesSync
    class InvalidResponseError < StandardError; end

    def initialize(client:)
      @client = client
    end

    def call
      activity_types = @client.activity_types
      raise InvalidResponseError unless valid_list?(activity_types)

      ActivityType.upsert_all(rows_for(activity_types), unique_by: :key) if activity_types.any?
      activity_types.size
    end

    private

    def valid_list?(activity_types)
      activity_types.all? { |activity_type| valid_element?(activity_type) } &&
        activity_types.map { |activity_type| activity_type["key"] }.uniq.size == activity_types.size
    end

    def valid_element?(activity_type)
      activity_type.is_a?(Hash) &&
        activity_type["key"].is_a?(String) && activity_type["key"].present? &&
        (activity_type["parent"].nil? || activity_type["parent"].is_a?(String))
    end

    def rows_for(activity_types)
      activity_types.map { |activity_type| { key: activity_type["key"], parent_key: activity_type["parent"] } }
    end
  end
end
