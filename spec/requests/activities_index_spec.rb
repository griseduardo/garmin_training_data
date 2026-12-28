require "rails_helper"

RSpec.describe "GET /activities", type: :request do
  let!(:running_type) { ActivityType.create!(key: "running") }
  let!(:strength_type) { ActivityType.create!(key: "strength_training", parent_key: "fitness_equipment") }

  def store_activity(activity_id:, start_time_local:, activity_type: running_type, **attributes)
    Activity.create!(
      activity_id: activity_id,
      start_time_local: Time.find_zone("UTC").parse(start_time_local),
      activity_type_id: activity_type.id,
      **attributes
    )
  end

  it "lists every stored activity with its Garmin fields" do
    store_activity(
      activity_id: 23_000_000_001, start_time_local: "2026-08-31 07:01:18",
      activity_name: "Morning Run", description: "Easy pace", distance: 10_012.5, duration: 3000.25,
      elevation_gain: 45.0, elevation_loss: 44.0, average_speed: 3.337, max_speed: 4.1, calories: 650.0,
      average_hr: 148.0, max_hr: 171.0, is_pr: true, type_id: 1, type_key: "running", parent_type_id: 17
    )
    store_activity(
      activity_id: 23_000_000_002, start_time_local: "2026-09-01 18:30:00", activity_type: strength_type,
      activity_name: "Strength", distance: 0.0, duration: 2400.5, average_speed: 0.0, calories: 210.0,
      average_hr: 101.0, max_hr: 140.0, is_pr: false, type_id: 13, type_key: "strength_training", parent_type_id: 29
    )

    get "/activities"

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq(
      [
        {
          "activity_id" => 23_000_000_002, "activity_name" => "Strength", "description" => nil,
          "start_time_local" => "2026-09-01 18:30:00", "distance" => 0.0, "duration" => 2400.5,
          "elevation_gain" => nil, "elevation_loss" => nil, "average_speed" => 0.0, "max_speed" => nil,
          "calories" => 210.0, "average_hr" => 101.0, "max_hr" => 140.0, "is_pr" => false,
          "type_id" => 13, "type_key" => "strength_training", "parent_type_id" => 29,
          "activity_type_id" => strength_type.id
        },
        {
          "activity_id" => 23_000_000_001, "activity_name" => "Morning Run", "description" => "Easy pace",
          "start_time_local" => "2026-08-31 07:01:18", "distance" => 10_012.5, "duration" => 3000.25,
          "elevation_gain" => 45.0, "elevation_loss" => 44.0, "average_speed" => 3.337, "max_speed" => 4.1,
          "calories" => 650.0, "average_hr" => 148.0, "max_hr" => 171.0, "is_pr" => true,
          "type_id" => 1, "type_key" => "running", "parent_type_id" => 17,
          "activity_type_id" => running_type.id
        }
      ]
    )
  end

  it "orders the activities by start time newest first and ties by activity id" do
    store_activity(activity_id: 23_000_000_010, start_time_local: "2026-07-01 06:00:00")
    store_activity(activity_id: 23_000_000_020, start_time_local: "2026-12-20 06:00:00")
    store_activity(activity_id: 23_000_000_030, start_time_local: "2026-10-05 19:15:00")
    store_activity(activity_id: 23_000_000_040, start_time_local: "2026-10-05 19:15:00")

    get "/activities"

    expect(response).to have_http_status(200)
    expect(response.parsed_body.map { |activity| activity["activity_id"] }).to eq(
      [ 23_000_000_020, 23_000_000_040, 23_000_000_030, 23_000_000_010 ]
    )
  end

  it "lists an empty array when no activity is stored" do
    get "/activities"

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq([])
  end

  it "lists the activities without any HTTP request" do
    store_activity(activity_id: 23_000_000_001, start_time_local: "2026-08-31 07:01:18")

    get "/activities"

    expect(response).to have_http_status(200)
    expect(response.parsed_body.map { |activity| activity["activity_id"] }).to eq([ 23_000_000_001 ])
    expect(a_request(:any, /.*/)).not_to have_been_made
  end
end
