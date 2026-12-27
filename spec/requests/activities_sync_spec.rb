require "rails_helper"

RSpec.describe "POST /activities/sync", type: :request do
  let(:api_key) { "test-personal-api-key" }
  let(:access_token) { jwt }
  let(:token_url) { "https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token" }
  let(:activities_url) { "https://personal.connectapi.garmin.com/activitylist-service/activities/search/activities" }
  let(:morning_run) do
    {
      "activityId" => 21_000_000_001,
      "activityName" => "Morning Run",
      "description" => "Easy pace",
      "startTimeLocal" => "2026-08-31 07:01:18",
      "distance" => 10_012.5,
      "duration" => 3000.25,
      "elevationGain" => 45.0,
      "elevationLoss" => 44.0,
      "averageSpeed" => 3.337,
      "maxSpeed" => 4.1,
      "calories" => 650.0,
      "averageHR" => 148.0,
      "maxHR" => 171.0,
      "isPR" => true,
      "activityType" => { "typeId" => 1, "typeKey" => "running", "parentTypeId" => 17 }
    }
  end
  let(:strength_session) do
    {
      "activityId" => 21_000_000_002,
      "activityName" => "Strength",
      "startTimeLocal" => "2026-09-01 18:30:00",
      "distance" => 0,
      "duration" => 2400.5,
      "averageSpeed" => 0.0,
      "calories" => 210.0,
      "averageHR" => 101.0,
      "maxHR" => 140.0,
      "isPR" => false,
      "activityType" => { "typeId" => 13, "typeKey" => "strength_training", "parentTypeId" => 29 }
    }
  end
  let(:morning_run_row) do
    {
      "activity_id" => 21_000_000_001, "activity_name" => "Morning Run", "description" => "Easy pace",
      "start_time_local" => "2026-08-31 07:01:18", "distance" => 10_012.5, "duration" => 3000.25,
      "elevation_gain" => 45.0, "elevation_loss" => 44.0, "average_speed" => 3.337, "max_speed" => 4.1,
      "calories" => 650.0, "average_hr" => 148.0, "max_hr" => 171.0, "is_pr" => true,
      "type_id" => 1, "type_key" => "running", "parent_type_id" => 17
    }
  end
  let(:strength_session_row) do
    {
      "activity_id" => 21_000_000_002, "activity_name" => "Strength", "description" => nil,
      "start_time_local" => "2026-09-01 18:30:00", "distance" => 0.0, "duration" => 2400.5,
      "elevation_gain" => nil, "elevation_loss" => nil, "average_speed" => 0.0, "max_speed" => nil,
      "calories" => 210.0, "average_hr" => 101.0, "max_hr" => 140.0, "is_pr" => false,
      "type_id" => 13, "type_key" => "strength_training", "parent_type_id" => 29
    }
  end

  around do |example|
    original_key = ENV["GARMIN_API_KEY"]
    original_cache = Rails.cache
    ENV["GARMIN_API_KEY"] = api_key
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    example.run
  ensure
    ENV["GARMIN_API_KEY"] = original_key
    Rails.cache = original_cache
  end

  def jwt(expires_at: 24.hours.from_now)
    [ { "alg" => "RS256" }.to_json, { "exp" => expires_at.to_i }.to_json, "signature" ]
      .map { |part| Base64.urlsafe_encode64(part, padding: false) }
      .join(".")
  end

  def stub_token(body: access_token, status: 200)
    stub_request(:post, token_url).to_return(status: status, body: body)
  end

  def stub_activities(activities, query: {}, start: 0, status: 200, body: activities.to_json)
    stub_request(:get, activities_url)
      .with(query: { "activityType" => "running", "start" => start.to_s, "limit" => "100" }.merge(query))
      .to_return(status: status, body: body, headers: { "Content-Type" => "application/json" })
  end

  def stored_activities
    Activity.order(:activity_id).map do |activity|
      activity.attributes.except("id", "created_at", "updated_at").merge("start_time_local" => activity.start_time_local.strftime("%Y-%m-%d %H:%M:%S"))
    end
  end

  it "ACTV-03 creates a row per new activity with its Garmin fields and answers the counts" do
    stub_token
    stub_activities([ morning_run, strength_session ], query: { "activitySubType" => "trail_running" })

    post "/activities/sync", params: { activityType: "running", activitySubType: "trail_running" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "found" => 2, "created" => 2, "updated" => 0 })
    expect(stored_activities).to eq([ morning_run_row, strength_session_row ])
  end

  it "ACTV-04 updates every column of a stored activity whose Garmin values changed without creating another row" do
    stored = Activity.create!(morning_run_row.merge("activity_name" => "Run", "description" => "old", "updated_at" => 2.days.ago))
    renamed_run = morning_run.except("description", "maxSpeed")
    stub_token
    stub_activities([ renamed_run ])

    post "/activities/sync", params: { activityType: "running" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "found" => 1, "created" => 0, "updated" => 1 })
    expect(stored_activities).to eq([ morning_run_row.merge("description" => nil, "max_speed" => nil) ])
    expect(stored.reload.updated_at).to be > 1.minute.ago
  end

  it "ACTV-14 leaves an unchanged stored activity untouched and does not count it as updated" do
    stored = Activity.create!(strength_session_row.merge("updated_at" => 2.days.ago))
    stub_token
    stub_activities([ strength_session, morning_run ])

    post "/activities/sync", params: { activityType: "running" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "found" => 2, "created" => 1, "updated" => 0 })
    expect(stored.reload.attributes).to eq(stored.attributes)
    expect(stored_activities).to eq([ morning_run_row, strength_session_row ])
  end

  it "ACTV-13 refuses real HTTP connections to external hosts during the suite" do
    expect { Faraday.get("https://personal.connectapi.garmin.com/") }.to raise_error(WebMock::NetConnectNotAllowedError)
  end
end
