class ActivityType < ApplicationRecord
  scope :with_activities, -> { where(id: Activity.select(:activity_type_id)) }
end
