require "rails_helper"

RSpec.describe Activity do
  let(:running_type) { create(:activity_type, key: "running") }

  it "has an activities table with the Garmin fields, timestamps and a unique index on activity_id" do
    columns = Activity.columns_hash
    activity_id_index = Activity.connection.indexes(:activities).find { |index| index.columns == [ "activity_id" ] }
    float_columns = %w[distance duration elevation_gain elevation_loss average_speed max_speed calories average_hr max_hr]

    expect(columns.keys).to contain_exactly(
      "id", "activity_id", "activity_name", "description", "start_time_local", *float_columns,
      "is_pr", "type_id", "type_key", "parent_type_id", "activity_type_id", "created_at", "updated_at"
    )
    expect(columns["activity_id"].sql_type).to eq("bigint")
    expect(columns.values_at("activity_name", "description", "start_time_local").map(&:type)).to eq([ :string, :text, :datetime ])
    expect(columns.values_at(*float_columns).map(&:type).uniq).to eq([ :float ])
    expect(columns.values_at("is_pr", "type_id", "type_key", "parent_type_id").map(&:type)).to eq([ :boolean, :integer, :string, :integer ])
    expect(columns["activity_id"].null).to be(false)
    expect(columns.except("id", "activity_id", "activity_type_id", "created_at", "updated_at").values.map(&:null).uniq).to eq([ true ])
    expect(activity_id_index&.unique).to be(true)
  end

  it "refuses a second row with the same activity_id" do
    create(:activity, activity_id: 21_000_000_001, activity_type_id: running_type.id)

    expect { create(:activity, activity_id: 21_000_000_001, activity_name: "Other", activity_type_id: running_type.id) }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(Activity.where(activity_id: 21_000_000_001).count).to eq(1)
  end

  it "has an activity_type_id column with a foreign key to activity_types" do
    column = Activity.columns_hash["activity_type_id"]
    foreign_key = Activity.connection.foreign_keys(:activities).find { |key| key.column == "activity_type_id" }

    expect(column.sql_type).to eq("bigint")
    expect(column.null).to be(false)
    expect(Activity.connection.indexes(:activities).map(&:columns)).to include([ "activity_type_id" ])
    expect(foreign_key.to_table).to eq("activity_types")
    expect(foreign_key.primary_key).to eq("id")
  end

  it "refuses an activity without a recorded activity type" do
    missing_type_id = running_type.id + 1

    expect { create(:activity, activity_id: 21_000_000_001, activity_type_id: nil) }.to raise_error(ActiveRecord::NotNullViolation)
    expect { create(:activity, activity_id: 21_000_000_002, activity_type_id: missing_type_id) }.to raise_error(ActiveRecord::InvalidForeignKey)
    expect(Activity.count).to eq(0)
  end
end
