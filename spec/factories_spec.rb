require "rails_helper"

RSpec.describe "FactoryBot factories" do
  let(:nullable_garmin_columns) do
    %w[
      activity_name description start_time_local distance duration elevation_gain elevation_loss
      average_speed max_speed calories average_hr max_hr is_pr type_id type_key parent_type_id
    ]
  end

  it "builds an activity type and an activity with only their required columns" do
    first_type = create(:activity_type)
    second_type = create(:activity_type)
    first_activity = create(:activity)
    second_activity = create(:activity)

    expect(first_type).to be_persisted
    expect(first_type.key).to be_present
    expect(first_type.key).not_to eq(second_type.key)
    expect([ first_type.parent_key, second_type.parent_key ]).to eq([ nil, nil ])
    expect(first_activity).to be_persisted
    expect(first_activity.activity_id).not_to eq(second_activity.activity_id)
    expect(first_activity.activity_type_id).not_to eq(second_activity.activity_type_id)
    expect(ActivityType.where(id: [ first_activity.activity_type_id, second_activity.activity_type_id ]).count).to eq(2)
    expect(ActivityType.count).to eq(4)
    expect(first_activity.attributes.values_at(*nullable_garmin_columns).uniq).to eq([ nil ])
  end
end
