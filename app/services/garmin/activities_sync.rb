module Garmin
  class ActivitiesSync
    class InvalidResponseError < StandardError; end
    class UnrecordedActivityTypeError < StandardError; end

    PAGE_SIZE = 100
    START_TIME_PATTERN = /\A\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\z/
    NUMBER_FIELDS = %w[distance duration elevationGain elevationLoss averageSpeed maxSpeed calories averageHR maxHR].freeze
    TEXT_FIELDS = %w[activityName description].freeze
    START_TIME_FORMAT = "%Y-%m-%d %H:%M:%S"

    def initialize(client:, activity_type:, activity_sub_type:)
      @client = client
      @filters = { activityType: activity_type, activitySubType: activity_sub_type }.compact_blank
    end

    def call
      activities = all_activities.uniq { |activity| activity["activityId"] }
      activity_type_ids = recorded_activity_type_ids(activities)
      rows = activities.map { |activity| row_for(activity).merge(activity_type_id: activity_type_ids[activity.dig("activityType", "typeKey")]) }
      stored = stored_rows_for(rows)
      Activity.upsert_all(rows, unique_by: :activity_id) if rows.any?
      {
        found: rows.size,
        created: rows.count { |row| !stored.key?(row[:activity_id]) },
        updated: rows.count { |row| stored.key?(row[:activity_id]) && stored[row[:activity_id]] != row }
      }
    end

    private

    def all_activities
      activities = []
      loop do
        page = @client.activities(@filters, start: activities.size, limit: PAGE_SIZE)
        raise InvalidResponseError unless page.all? { |activity| valid_activity?(activity) }

        activities.concat(page)
        return activities if page.size < PAGE_SIZE
      end
    end

    def valid_activity?(activity)
      activity.is_a?(Hash) &&
        activity["activityId"].is_a?(Integer) &&
        valid_start_time?(activity["startTimeLocal"]) &&
        NUMBER_FIELDS.all? { |field| activity[field].nil? || activity[field].is_a?(Numeric) } &&
        TEXT_FIELDS.all? { |field| activity[field].nil? || activity[field].is_a?(String) } &&
        [ nil, true, false ].include?(activity["isPR"]) &&
        valid_activity_type?(activity["activityType"])
    end

    def valid_start_time?(start_time)
      start_time.is_a?(String) && start_time.match?(START_TIME_PATTERN) && DateTime.strptime(start_time, START_TIME_FORMAT)
    rescue Date::Error
      false
    end

    def valid_activity_type?(activity_type)
      activity_type.is_a?(Hash) &&
        activity_type["typeId"].is_a?(Integer) &&
        activity_type["typeKey"].is_a?(String) && !activity_type["typeKey"].empty? &&
        activity_type["parentTypeId"].is_a?(Integer)
    end

    def recorded_activity_type_ids(activities)
      type_keys = activities.map { |activity| activity.dig("activityType", "typeKey") }.uniq
      activity_type_ids = ActivityType.where(key: type_keys).pluck(:key, :id).to_h
      unrecorded_key = type_keys.find { |type_key| !activity_type_ids.key?(type_key) }
      raise UnrecordedActivityTypeError, "Activity type #{unrecorded_key} is not recorded" if unrecorded_key

      activity_type_ids
    end

    def stored_rows_for(rows)
      Activity.where(activity_id: rows.pluck(:activity_id)).to_h do |activity|
        [ activity.activity_id, activity.attributes.symbolize_keys.slice(*rows.first.keys) ]
      end
    end

    def row_for(activity)
      activity_type = activity["activityType"]
      {
        activity_id: activity["activityId"],
        activity_name: activity["activityName"],
        description: activity["description"],
        start_time_local: Time.find_zone("UTC").strptime(activity["startTimeLocal"], START_TIME_FORMAT),
        distance: activity["distance"],
        duration: activity["duration"],
        elevation_gain: activity["elevationGain"],
        elevation_loss: activity["elevationLoss"],
        average_speed: activity["averageSpeed"],
        max_speed: activity["maxSpeed"],
        calories: activity["calories"],
        average_hr: activity["averageHR"],
        max_hr: activity["maxHR"],
        is_pr: activity["isPR"],
        type_id: activity_type["typeId"],
        type_key: activity_type["typeKey"],
        parent_type_id: activity_type["parentTypeId"]
      }
    end
  end
end
