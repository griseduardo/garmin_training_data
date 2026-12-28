require "rails_helper"

RSpec.describe ActivityType do
  it "has an activity_types table with key, parent_key, timestamps and a unique index on key" do
    columns = ActivityType.columns_hash
    key_index = ActivityType.connection.indexes(:activity_types).find { |index| index.columns == [ "key" ] }

    expect(columns.keys).to contain_exactly("id", "key", "parent_key", "created_at", "updated_at")
    expect(columns.values_at("key", "parent_key").map(&:type)).to eq([ :string, :string ])
    expect(columns["key"].null).to be(false)
    expect(columns["parent_key"].null).to be(true)
    expect(key_index&.unique).to be(true)
  end

  it "refuses a second row with the same key" do
    create(:activity_type, key: "running")

    expect { create(:activity_type, key: "running", parent_key: "other") }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(ActivityType.where(key: "running").count).to eq(1)
  end
end
