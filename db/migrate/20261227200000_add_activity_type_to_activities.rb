class AddActivityTypeToActivities < ActiveRecord::Migration[8.1]
  def change
    add_reference :activities, :activity_type, null: false, foreign_key: true
  end
end
