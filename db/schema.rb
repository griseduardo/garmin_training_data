# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_27_200000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "activities", force: :cascade do |t|
    t.bigint "activity_id", null: false
    t.string "activity_name"
    t.text "description"
    t.datetime "start_time_local"
    t.float "distance"
    t.float "duration"
    t.float "elevation_gain"
    t.float "elevation_loss"
    t.float "average_speed"
    t.float "max_speed"
    t.float "calories"
    t.float "average_hr"
    t.float "max_hr"
    t.boolean "is_pr"
    t.integer "type_id"
    t.string "type_key"
    t.integer "parent_type_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "activity_type_id", null: false
    t.index ["activity_id"], name: "index_activities_on_activity_id", unique: true
    t.index ["activity_type_id"], name: "index_activities_on_activity_type_id"
  end

  create_table "activity_types", force: :cascade do |t|
    t.string "key", null: false
    t.string "parent_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_activity_types_on_key", unique: true
  end

  add_foreign_key "activities", "activity_types"
end
