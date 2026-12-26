class CreateActivityTypes < ActiveRecord::Migration[8.1]
  def change
    create_table :activity_types do |t|
      t.string :key, null: false
      t.string :parent_key

      t.timestamps
    end
    add_index :activity_types, :key, unique: true
  end
end
