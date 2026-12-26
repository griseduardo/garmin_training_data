module Garmin
  class ActivityTypesSync
    def initialize(client:)
      @client = client
    end

    def call
      activity_types = @client.activity_types
      ActivityType.upsert_all(rows_for(activity_types), unique_by: :key) if activity_types.any?
      activity_types.size
    end

    private

    def rows_for(activity_types)
      activity_types.map { |activity_type| { key: activity_type["key"], parent_key: activity_type["parent"] } }
    end
  end
end
