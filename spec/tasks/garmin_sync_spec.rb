require "rails_helper"
require "rake"

RSpec.describe "bin/rails garmin:sync" do
  let(:api_key) { "test-personal-api-key" }
  let(:access_token) { jwt }
  let(:token_url) { "https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token" }
  let(:activity_types_url) { "https://personal.connectapi.garmin.com/activity-service/activity/activityTypes/simple" }
  let(:activities_url) { "https://personal.connectapi.garmin.com/activitylist-service/activities/search/activities" }
  let(:activity_types) do
    [ { "key" => "running" }, { "key" => "fitness_equipment" }, { "key" => "strength_training", "parent" => "fitness_equipment" } ]
  end
  let(:morning_run) do
    {
      "activityId" => 21_000_000_001,
      "activityName" => "Morning Run",
      "startTimeLocal" => "2026-08-31 07:01:18",
      "distance" => 10_012.5,
      "isPR" => true,
      "activityType" => { "typeId" => 1, "typeKey" => "running", "parentTypeId" => 17 }
    }
  end
  let(:strength_session) do
    {
      "activityId" => 21_000_000_002,
      "activityName" => "Strength",
      "startTimeLocal" => "2026-09-01 18:30:00",
      "isPR" => false,
      "activityType" => { "typeId" => 13, "typeKey" => "strength_training", "parentTypeId" => 29 }
    }
  end

  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?("garmin:sync")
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

  def run_sync
    output = StringIO.new
    original_stdout = $stdout
    $stdout = output
    exit_status = begin
      Rake::Task["garmin:sync"].reenable
      Rake::Task["garmin:sync"].invoke
      nil
    rescue SystemExit => system_exit
      system_exit.status
    ensure
      $stdout = original_stdout
    end
    [ output.string, exit_status ]
  end

  def stub_token(body: access_token, status: 200)
    stub_request(:post, token_url).to_return(status: status, body: body)
  end

  def stub_activity_types(body: activity_types.to_json, status: 200)
    stub_request(:get, activity_types_url).to_return(status: status, body: body, headers: { "Content-Type" => "application/json" })
  end

  def stub_activities(activities, start: 0, status: 200, body: activities.to_json)
    stub_request(:get, activities_url)
      .with(query: { "start" => start.to_s, "limit" => "100" })
      .to_return(status: status, body: body, headers: { "Content-Type" => "application/json" })
  end

  def activities_page(first_id, size)
    Array.new(size) { |index| morning_run.merge("activityId" => first_id + index) }
  end

  def stored_activity_types
    ActivityType.order(:key).pluck(:key, :parent_key)
  end

  it "records the activity types and prints how many were synced" do
    create(:activity_type, key: "strength_training", parent_key: "old_parent")
    stub_token
    stub_activity_types
    stub_activities([])

    output, exit_status = run_sync

    expect(output.lines.first).to eq("Activity types synced: 3\n")
    expect(exit_status).to eq(0)
    expect(stored_activity_types).to eq([ [ "fitness_equipment", nil ], [ "running", nil ], [ "strength_training", "fitness_equipment" ] ])
  end

  it "records every activity without filters and prints the counts" do
    stub_token
    stub_activity_types
    first_page = stub_activities(activities_page(30_000_000_000, 99) + [ strength_session ])
    last_page = stub_activities(activities_page(30_000_000_100, 3), start: 100)

    output, exit_status = run_sync

    expect(output).to eq("Activity types synced: 3\nActivities: found 103, created 103, updated 0\n")
    expect(exit_status).to eq(0)
    expect(first_page).to have_been_requested.once
    expect(last_page).to have_been_requested.once
    expect(a_request(:get, /search/)).to have_been_made.times(2)
    expect(Activity.count).to eq(103)
    expect(Activity.where(type_key: "running").pluck(:activity_type_id).uniq).to eq([ ActivityType.find_by!(key: "running").id ])
    expect(Activity.find_by!(activity_id: strength_session["activityId"]).activity_type_id).to eq(ActivityType.find_by!(key: "strength_training").id)
  end

  it "counts the stored activities it updates or leaves unchanged on a later run" do
    stub_token
    stub_activity_types
    stub_activities([ morning_run, strength_session ])
    run_sync
    stub_activities([ morning_run.merge("activityName" => "Renamed"), strength_session ])

    output, exit_status = run_sync

    expect(output).to eq("Activity types synced: 3\nActivities: found 2, created 0, updated 1\n")
    expect(exit_status).to eq(0)
    expect(Activity.count).to eq(2)
  end

  context "when the tables already hold data" do
    let!(:walking_type) { create(:activity_type, key: "walking", parent_key: "old_parent") }
    let!(:stored_activity) do
      create(:activity, activity_id: 21_000_000_009, activity_name: "Stored walk", type_key: "walking", activity_type_id: walking_type.id)
    end

    def expect_activities_unchanged
      expect(Activity.all.map(&:attributes)).to eq([ stored_activity.reload.attributes ])
      expect(Activity.pluck(:activity_name)).to eq([ "Stored walk" ])
    end

    {
      nil => "GARMIN_API_KEY is not set",
      "" => "GARMIN_API_KEY is not set",
      "   " => "GARMIN_API_KEY is not set",
      "test-personal\napi-key" => "GARMIN_API_KEY is invalid",
      "test-personal\rapi-key" => "GARMIN_API_KEY is invalid"
    }.each do |broken_key, message|
      it "prints the API key problem without any request and exits 1 (#{broken_key.inspect})" do
        ENV["GARMIN_API_KEY"] = broken_key

        output, exit_status = run_sync

        expect(output).to eq("#{message}\n")
        expect(exit_status).to eq(1)
        expect(a_request(:any, /.*/)).not_to have_been_made
        expect(stored_activity_types).to eq([ [ "walking", "old_parent" ] ])
        expect_activities_unchanged
      end
    end

    {
      "rejected token request" => [ -> { stub_token(status: 401, body: "Unauthorized") }, "Garmin authentication failed: HTTP 401" ],
      "invalid token" => [ -> { stub_token(body: "not-a-jwt") }, "Garmin authentication failed: invalid token" ],
      "failed request" => [ -> { stub_token; stub_activity_types(status: 500, body: "Error") }, "Garmin activity types request failed: HTTP 500" ],
      "body not a JSON array" => [ -> { stub_token; stub_activity_types(body: '{"key":"running"}') }, "Garmin activity types request failed: HTTP 200" ],
      "timeout" => [ -> { stub_token; stub_request(:get, activity_types_url).to_raise(Net::ReadTimeout) }, "Garmin request failed: Faraday::TimeoutError" ],
      "repeated key" => [ -> { stub_token; stub_activity_types(body: (activity_types + [ { "key" => "running" } ]).to_json) }, "Garmin activity types response is invalid" ],
      "element without key" => [ -> { stub_token; stub_activity_types(body: (activity_types + [ { "parent" => "running" } ]).to_json) }, "Garmin activity types response is invalid" ]
    }.each do |scenario, (stub_scenario, message)|
      it "prints the activity types failure, writes nothing and exits 1 (#{scenario})" do
        instance_exec(&stub_scenario)

        output, exit_status = run_sync

        expect(output).to eq("#{message}\n")
        expect(exit_status).to eq(1)
        expect(a_request(:get, /search/)).not_to have_been_made
        expect(stored_activity_types).to eq([ [ "walking", "old_parent" ] ])
        expect_activities_unchanged
      end
    end

    {
      "failed later page" => [ -> { stub_activities(activities_page(30_000_000_000, 100)); stub_activities([], start: 100, status: 500, body: "Error") }, "Garmin activities request failed: HTTP 500" ],
      "rejected search" => [ -> { stub_activities([], status: 400, body: "{}") }, "Garmin rejected the activity type or subtype" ],
      "invalid activity" => [ -> { stub_activities([ morning_run, morning_run.merge("activityId" => "x") ]) }, "Garmin activities response is invalid" ],
      "unrecorded activity type" => [ -> { stub_activities([ morning_run.merge("activityType" => { "typeId" => 2, "typeKey" => "cycling", "parentTypeId" => 17 }) ]) }, "Activity type cycling is not recorded" ],
      "timeout" => [ -> { stub_request(:get, /search/).to_raise(Net::ReadTimeout) }, "Garmin request failed: Faraday::TimeoutError" ]
    }.each do |scenario, (stub_scenario, message)|
      it "keeps the activity types when the activities fail and exits 1 (#{scenario})" do
        stub_token
        stub_activity_types
        instance_exec(&stub_scenario)

        output, exit_status = run_sync

        expect(output).to eq("Activity types synced: 3\n#{message}\n")
        expect(exit_status).to eq(1)
        expect(stored_activity_types).to eq([ [ "fitness_equipment", nil ], [ "running", nil ], [ "strength_training", "fitness_equipment" ], [ "walking", "old_parent" ] ])
        expect_activities_unchanged
      end
    end
  end

  {
    "success" => -> { stub_token; stub_activity_types; stub_activities([ morning_run ]) },
    "broken key" => -> { ENV["GARMIN_API_KEY"] = "#{api_key}\nsecond-line" },
    "rejected token" => -> { stub_token(status: 401, body: "bad key #{api_key}") },
    "failed activity types" => -> { stub_token; stub_activity_types(status: 403, body: access_token) },
    "failed activities" => -> { stub_token; stub_activity_types; stub_activities([], status: 403, body: access_token) },
    "invalid activity" => -> { stub_token; stub_activity_types; stub_activities([ morning_run.merge("activityName" => access_token, "activityId" => api_key) ]) },
    "unrecorded activity type" => -> { stub_token; stub_activity_types; stub_activities([ morning_run.merge("activityType" => { "typeId" => 2, "typeKey" => "cycling", "parentTypeId" => 17 }) ]) },
    "timeout" => -> { stub_token; stub_activity_types; stub_request(:get, /search/).to_timeout }
  }.each do |scenario, stub_scenario|
    it "keeps the API key and the bearer token out of the sync output and the Rails log on #{scenario}" do
      instance_exec(&stub_scenario)
      log = StringIO.new
      log_capture = ActiveSupport::Logger.new(log)
      Rails.logger.broadcast_to(log_capture)

      output, = begin
        run_sync
      ensure
        Rails.logger.stop_broadcasting_to(log_capture)
      end

      expect(output).not_to be_empty
      expect(output + log.string).not_to include(api_key)
      expect(output + log.string).not_to include(access_token)
    end
  end

  it "refuses real HTTP connections to external hosts while syncing" do
    expect { Faraday.get("https://personal.connectapi.garmin.com/") }.to raise_error(WebMock::NetConnectNotAllowedError)
  end
end
