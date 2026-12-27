require "rails_helper"

RSpec.describe Activity do
  it "ACTV-01 has an activities table with the Garmin fields, timestamps and a unique index on activity_id" do
    columns = Activity.columns_hash
    activity_id_index = Activity.connection.indexes(:activities).find { |index| index.columns == [ "activity_id" ] }
    float_columns = %w[distance duration elevation_gain elevation_loss average_speed max_speed calories average_hr max_hr]

    expect(columns.keys).to contain_exactly(
      "id", "activity_id", "activity_name", "description", "start_time_local", *float_columns,
      "is_pr", "type_id", "type_key", "parent_type_id", "created_at", "updated_at"
    )
    expect(columns["activity_id"].sql_type).to eq("bigint")
    expect(columns.values_at("activity_name", "description", "start_time_local").map(&:type)).to eq([ :string, :text, :datetime ])
    expect(columns.values_at(*float_columns).map(&:type).uniq).to eq([ :float ])
    expect(columns.values_at("is_pr", "type_id", "type_key", "parent_type_id").map(&:type)).to eq([ :boolean, :integer, :string, :integer ])
    expect(columns["activity_id"].null).to be(false)
    expect(columns.except("id", "activity_id", "created_at", "updated_at").values.map(&:null).uniq).to eq([ true ])
    expect(activity_id_index&.unique).to be(true)
  end

  it "ACTV-05 refuses a second row with the same activity_id" do
    Activity.create!(activity_id: 21_000_000_001)

    expect { Activity.create!(activity_id: 21_000_000_001, activity_name: "Other") }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(Activity.where(activity_id: 21_000_000_001).count).to eq(1)
  end
end
