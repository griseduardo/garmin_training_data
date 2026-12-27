class CreateActivities < ActiveRecord::Migration[8.1]
  def change
    create_table :activities do |t|
      t.bigint :activity_id, null: false
      t.string :activity_name
      t.text :description
      t.datetime :start_time_local
      t.float :distance
      t.float :duration
      t.float :elevation_gain
      t.float :elevation_loss
      t.float :average_speed
      t.float :max_speed
      t.float :calories
      t.float :average_hr
      t.float :max_hr
      t.boolean :is_pr
      t.integer :type_id
      t.string :type_key
      t.integer :parent_type_id

      t.timestamps
    end
    add_index :activities, :activity_id, unique: true
  end
end
