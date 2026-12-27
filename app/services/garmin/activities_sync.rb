module Garmin
  class ActivitiesSync
    PAGE_SIZE = 100
    START_TIME_FORMAT = "%Y-%m-%d %H:%M:%S"

    def initialize(client:, activity_type:, activity_sub_type:)
      @client = client
      @filters = { activityType: activity_type, activitySubType: activity_sub_type }.compact_blank
    end

    def call
      rows = all_activities.uniq { |activity| activity["activityId"] }.map { |activity| row_for(activity) }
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
        activities.concat(page)
        return activities if page.size < PAGE_SIZE
      end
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
