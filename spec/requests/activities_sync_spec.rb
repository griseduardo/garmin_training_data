require "rails_helper"

RSpec.describe "POST /activities/sync", type: :request do
  let(:api_key) { "test-personal-api-key" }
  let(:access_token) { jwt }
  let(:token_url) { "https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token" }
  let(:activities_url) { "https://personal.connectapi.garmin.com/activitylist-service/activities/search/activities" }
  let!(:running_type) { create(:activity_type, key: "running") }
  let!(:strength_type) { create(:activity_type, key: "strength_training", parent_key: "fitness_equipment") }
  let(:cycling_type_reference) { { "typeId" => 2, "typeKey" => "cycling", "parentTypeId" => 17 } }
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
      "type_id" => 1, "type_key" => "running", "parent_type_id" => 17, "activity_type_id" => running_type.id
    }
  end
  let(:strength_session_row) do
    {
      "activity_id" => 21_000_000_002, "activity_name" => "Strength", "description" => nil,
      "start_time_local" => "2026-09-01 18:30:00", "distance" => 0.0, "duration" => 2400.5,
      "elevation_gain" => nil, "elevation_loss" => nil, "average_speed" => 0.0, "max_speed" => nil,
      "calories" => 210.0, "average_hr" => 101.0, "max_hr" => 140.0, "is_pr" => false,
      "type_id" => 13, "type_key" => "strength_training", "parent_type_id" => 29, "activity_type_id" => strength_type.id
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

  it "creates a row per new activity with its Garmin fields and answers the counts" do
    stub_token
    stub_activities([ morning_run, strength_session ], query: { "activitySubType" => "trail_running" })

    post "/activities/sync", params: { activityType: "running", activitySubType: "trail_running" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "found" => 2, "created" => 2, "updated" => 0 })
    expect(stored_activities).to eq([ morning_run_row, strength_session_row ])
  end

  it "updates every column of a stored activity whose Garmin values changed without creating another row" do
    stored = create(:activity, morning_run_row.merge("activity_name" => "Run", "description" => "old", "updated_at" => 2.days.ago))
    renamed_run = morning_run.except("description", "maxSpeed")
    stub_token
    stub_activities([ renamed_run ])

    post "/activities/sync", params: { activityType: "running" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "found" => 1, "created" => 0, "updated" => 1 })
    expect(stored_activities).to eq([ morning_run_row.merge("description" => nil, "max_speed" => nil) ])
    expect(stored.reload.updated_at).to be > 1.minute.ago
  end

  it "leaves an unchanged stored activity untouched and does not count it as updated" do
    stored = create(:activity, strength_session_row.merge("updated_at" => 2.days.ago))
    stub_token
    stub_activities([ strength_session, morning_run ])

    post "/activities/sync", params: { activityType: "running" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "found" => 2, "created" => 1, "updated" => 0 })
    expect(stored.reload.attributes).to eq(stored.attributes)
    expect(stored_activities).to eq([ morning_run_row, strength_session_row ])
  end

  it "links each created and updated activity to the activity type of its type key" do
    stored = create(:activity, morning_run_row.merge("type_id" => 13, "type_key" => "strength_training", "parent_type_id" => 29, "activity_type_id" => strength_type.id))
    stub_token
    stub_activities([ morning_run, strength_session ])

    post "/activities/sync", params: { activityType: "running" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "found" => 2, "created" => 1, "updated" => 1 })
    expect(stored.reload.activity_type_id).to eq(running_type.id)
    expect(Activity.find_by(activity_id: strength_session["activityId"]).activity_type_id).to eq(strength_type.id)
  end

  def activities_page(first_id, size)
    Array.new(size) { |index| morning_run.merge("activityId" => first_id + index) }
  end

  it "requests pages of 100 from start 0 until a page holds fewer than 100 activities" do
    stub_token
    first_page = stub_activities(activities_page(30_000_000_000, 100), query: { "activitySubType" => "trail_running" })
    second_page = stub_activities(activities_page(30_000_000_100, 100), query: { "activitySubType" => "trail_running" }, start: 100)
    last_page = stub_activities(activities_page(30_000_000_200, 2), query: { "activitySubType" => "trail_running" }, start: 200)

    post "/activities/sync", params: { activityType: "running", activitySubType: "trail_running" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "found" => 202, "created" => 202, "updated" => 0 })
    expect(Activity.order(:activity_id).pluck(:activity_id)).to eq((30_000_000_000...30_000_000_202).to_a)
    expect(first_page).to have_been_requested.once
    expect(second_page).to have_been_requested.once
    expect(last_page).to have_been_requested.once
    expect(a_request(:get, /search/)).to have_been_made.times(3)
  end

  it "omits activitySubType when it is not given and stops after an empty page" do
    stub_token
    first_page = stub_activities(activities_page(30_000_000_000, 100))
    empty_page = stub_activities([], start: 100)

    post "/activities/sync", params: { activityType: "running" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "found" => 100, "created" => 100, "updated" => 0 })
    expect(first_page).to have_been_requested.once
    expect(empty_page).to have_been_requested.once
    expect(a_request(:get, /search/)).to have_been_made.times(2)
  end

  it "records once, with its first values, an activity that two pages hold" do
    shifted_run = morning_run.merge("activityId" => 30_000_000_099, "activityName" => "Renamed later")
    stub_token
    stub_activities(activities_page(30_000_000_000, 100))
    stub_activities([ shifted_run, strength_session ], start: 100)

    post "/activities/sync", params: { activityType: "running" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "found" => 101, "created" => 101, "updated" => 0 })
    expect(Activity.where(activity_id: 30_000_000_099).pluck(:activity_name)).to eq([ "Morning Run" ])
    expect(Activity.count).to eq(101)
  end

  [ nil, "", "   " ].each do |missing_type|
    it "answers 400 for a missing activityType without any request (#{missing_type.inspect})" do
      post "/activities/sync", params: { activityType: missing_type, activitySubType: "trail_running" }.compact

      expect(response).to have_http_status(400)
      expect(response.parsed_body).to eq({ "error" => "activityType is required" })
      expect(a_request(:any, /.*/)).not_to have_been_made
    end
  end

  context "when the table already holds an activity" do
    let!(:stored) { create(:activity, morning_run_row.merge("activity_name" => "Stored name")) }

    def expect_table_unchanged
      expect(Activity.all.map(&:attributes)).to eq([ stored.reload.attributes ])
      expect(Activity.pluck(:activity_name)).to eq([ "Stored name" ])
    end

    {
      nil => "GARMIN_API_KEY is not set",
      "" => "GARMIN_API_KEY is not set",
      "   " => "GARMIN_API_KEY is not set",
      "test-personal\napi-key" => "GARMIN_API_KEY is invalid",
      "test-personal\rapi-key" => "GARMIN_API_KEY is invalid"
    }.each do |broken_key, message|
      it "answers 500 for a missing or broken API key without any request (#{broken_key.inspect})" do
        ENV["GARMIN_API_KEY"] = broken_key

        post "/activities/sync", params: { activityType: "running" }

        expect(response).to have_http_status(500)
        expect(response.parsed_body).to eq({ "error" => message })
        expect(a_request(:any, /.*/)).not_to have_been_made
        expect_table_unchanged
      end
    end

    it "answers 422 when Garmin rejects the filters on a later page and writes nothing" do
      stub_token
      stub_activities(activities_page(30_000_000_000, 99) + [ morning_run ])
      stub_activities([], start: 100, status: 400, body: "{}")

      post "/activities/sync", params: { activityType: "running" }

      expect(response).to have_http_status(422)
      expect(response.parsed_body).to eq({ "error" => "Garmin rejected the activity type or subtype" })
      expect_table_unchanged
    end

    it "answers 422 when Garmin rejects the filters on the first page" do
      stub_token
      stub_activities([], query: { "activitySubType" => "road_cycling" }, status: 400, body: "{}")

      post "/activities/sync", params: { activityType: "running", activitySubType: "road_cycling" }

      expect(response).to have_http_status(422)
      expect(response.parsed_body).to eq({ "error" => "Garmin rejected the activity type or subtype" })
      expect_table_unchanged
    end

    it "answers 422 for an activity whose type is not recorded and writes nothing" do
      stub_token
      stub_activities(activities_page(30_000_000_000, 100))
      stub_activities([ strength_session, morning_run.merge("activityId" => 30_000_000_100, "activityType" => cycling_type_reference) ], start: 100)

      post "/activities/sync", params: { activityType: "running" }

      expect(response).to have_http_status(422)
      expect(response.parsed_body).to eq({ "error" => "Activity type cycling is not recorded" })
      expect_table_unchanged
    end

    {
      "rejected token request" => [ -> { stub_token(status: 401, body: "Unauthorized") }, "Garmin authentication failed: HTTP 401" ],
      "invalid token" => [ -> { stub_token(body: "not-a-jwt") }, "Garmin authentication failed: invalid token" ],
      "failed later page" => [ -> { stub_token; stub_activities(activities_page(30_000_000_000, 100)); stub_activities([], start: 100, status: 500, body: "Error") }, "Garmin activities request failed: HTTP 500" ],
      "forbidden search" => [ -> { stub_token; stub_activities([], status: 403, body: "Forbidden") }, "Garmin activities request failed: HTTP 403" ],
      "body not a JSON array" => [ -> { stub_token; stub_activities([], body: morning_run.to_json) }, "Garmin activities request failed: HTTP 200" ],
      "body not JSON" => [ -> { stub_token; stub_activities([], body: "<html>") }, "Garmin activities request failed: HTTP 200" ],
      "timeout" => [ -> { stub_token; stub_request(:get, /search/).to_raise(Net::ReadTimeout) }, "Garmin request failed: Faraday::TimeoutError" ],
      "connection failure" => [ -> { stub_request(:post, token_url).to_raise(Errno::ECONNREFUSED) }, "Garmin request failed: Faraday::ConnectionFailed" ]
    }.each do |scenario, (stub_scenario, message)|
      it "answers 502 with the Garmin failure message and records no activity (#{scenario})" do
        instance_exec(&stub_scenario)

        post "/activities/sync", params: { activityType: "running" }

        expect(response).to have_http_status(502)
        expect(response.parsed_body).to eq({ "error" => message })
        expect_table_unchanged
      end
    end

    {
      "element not an object" => -> { "run" },
      "missing activityId" => -> { morning_run.except("activityId") },
      "activityId not an integer" => -> { morning_run.merge("activityId" => "21000000001") },
      "missing startTimeLocal" => -> { morning_run.except("startTimeLocal") },
      "startTimeLocal in another format" => -> { morning_run.merge("startTimeLocal" => "2026-08-31T07:01:18") },
      "startTimeLocal not a date" => -> { morning_run.merge("startTimeLocal" => "2026-02-30 07:01:18") },
      "number field not a number" => -> { morning_run.merge("distance" => "10012.5") },
      "heart rate not a number" => -> { morning_run.merge("maxHR" => true) },
      "activityName not a string" => -> { morning_run.merge("activityName" => 1) },
      "description not a string" => -> { morning_run.merge("description" => [ "Easy" ]) },
      "isPR not a boolean" => -> { morning_run.merge("isPR" => "true") },
      "missing activityType" => -> { morning_run.except("activityType") },
      "typeId not an integer" => -> { morning_run.merge("activityType" => { "typeId" => "1", "typeKey" => "running", "parentTypeId" => 17 }) },
      "empty typeKey" => -> { morning_run.merge("activityType" => { "typeId" => 1, "typeKey" => "", "parentTypeId" => 17 }) },
      "missing parentTypeId" => -> { morning_run.merge("activityType" => { "typeId" => 1, "typeKey" => "running" }) }
    }.each do |scenario, invalid_activity|
      it "answers 502 for an invalid activity on a later page and writes nothing (#{scenario})" do
        stub_token
        stub_activities(activities_page(30_000_000_000, 100))
        stub_activities([ strength_session, instance_exec(&invalid_activity) ], start: 100)

        post "/activities/sync", params: { activityType: "running" }

        expect(response).to have_http_status(502)
        expect(response.parsed_body).to eq({ "error" => "Garmin activities response is invalid" })
        expect_table_unchanged
      end
    end
  end

  {
    "success" => -> { stub_token; stub_activities([ morning_run ]) },
    "missing activityType" => -> { @params = {} },
    "rejected token" => -> { stub_token(status: 401, body: "bad key #{api_key}") },
    "rejected filters" => -> { stub_token; stub_activities([], status: 400, body: access_token) },
    "failed search" => -> { stub_token; stub_activities([], status: 403, body: access_token) },
    "invalid activity" => -> { stub_token; stub_activities([ morning_run.merge("activityName" => 1, "description" => access_token, "activityId" => api_key) ]) },
    "unrecorded activity type" => -> { stub_token; stub_activities([ morning_run.merge("activityType" => cycling_type_reference) ]) },
    "timeout" => -> { stub_token; stub_request(:get, /search/).to_timeout }
  }.each do |scenario, stub_scenario|
    it "keeps the API key and the bearer token out of the activities response and the Rails log on #{scenario}" do
      @params = { activityType: "running" }
      instance_exec(&stub_scenario)
      log = StringIO.new
      log_capture = ActiveSupport::Logger.new(log)
      Rails.logger.broadcast_to(log_capture)

      begin
        post "/activities/sync", params: @params
      ensure
        Rails.logger.stop_broadcasting_to(log_capture)
      end

      expect(log.string).to include("/activities/sync")
      expect(response.body + log.string).not_to include(api_key)
      expect(response.body + log.string).not_to include(access_token)
    end
  end

  it "keeps a broken API key out of the activities response and the Rails log" do
    ENV["GARMIN_API_KEY"] = "#{api_key}\nsecond-line"
    log = StringIO.new
    log_capture = ActiveSupport::Logger.new(log)
    Rails.logger.broadcast_to(log_capture)

    begin
      post "/activities/sync", params: { activityType: "running" }
    ensure
      Rails.logger.stop_broadcasting_to(log_capture)
    end

    expect(log.string).to include("/activities/sync")
    expect(response.body + log.string).not_to include(api_key)
  end

  it "refuses real HTTP connections to external hosts while recording activities" do
    expect { Faraday.get("https://personal.connectapi.garmin.com/") }.to raise_error(WebMock::NetConnectNotAllowedError)
  end
end
