require "rails_helper"

RSpec.describe "POST /activity_types/sync", type: :request do
  let(:api_key) { "test-personal-api-key" }
  let(:access_token) { jwt }
  let(:token_url) { "https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token" }
  let(:activity_types_url) { "https://personal.connectapi.garmin.com/activity-service/activity/activityTypes/simple" }
  let(:activity_types) { [ { "key" => "running" }, { "key" => "trail_running", "parent" => "running" }, { "key" => "cycling" } ] }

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

  def stub_activity_types(body: activity_types.to_json, status: 200)
    stub_request(:get, activity_types_url).to_return(status: status, body: body, headers: { "Content-Type" => "application/json" })
  end

  def stored_activity_types
    ActivityType.order(:key).pluck(:key, :parent_key)
  end

  it "creates a row for each new activity type and answers the number of types returned" do
    stub_token
    stub_activity_types

    post "/activity_types/sync"

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "synced" => 3 })
    expect(stored_activity_types).to eq([ [ "cycling", nil ], [ "running", nil ], [ "trail_running", "running" ] ])
  end

  it "creates a row for a key made only of spaces, which is a non-empty string" do
    stub_token
    stub_activity_types(body: [ { "key" => " " } ].to_json)

    post "/activity_types/sync"

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "synced" => 1 })
    expect(stored_activity_types).to eq([ [ " ", nil ] ])
  end

  it "updates the parent of a stored type without creating another row" do
    create(:activity_type, key: "trail_running", parent_key: "hiking")
    create(:activity_type, key: "cycling", parent_key: "other")
    stub_token
    stub_activity_types

    post "/activity_types/sync"

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq({ "synced" => 3 })
    expect(stored_activity_types).to eq([ [ "cycling", nil ], [ "running", nil ], [ "trail_running", "running" ] ])
  end

  it "keeps unchanged a stored type that Garmin no longer returns" do
    legacy = create(:activity_type, key: "legacy_sport", parent_key: "other", updated_at: 2.days.ago)
    stub_token
    stub_activity_types

    post "/activity_types/sync"

    expect(response).to have_http_status(200)
    expect(legacy.reload.attributes).to eq(legacy.attributes)
    expect(stored_activity_types).to include([ "legacy_sport", "other" ])
    expect(ActivityType.count).to eq(4)
  end

  context "when the table already holds a type" do
    let!(:stored) { create(:activity_type, key: "running", parent_key: "other") }

    def expect_table_unchanged
      expect(ActivityType.pluck(:id, :key, :parent_key)).to eq([ [ stored.id, "running", "other" ] ])
    end

    [ nil, "", "   " ].each do |missing_key|
      it "answers 500 for a missing API key without any request (#{missing_key.inspect})" do
        ENV["GARMIN_API_KEY"] = missing_key

        post "/activity_types/sync"

        expect(response).to have_http_status(500)
        expect(response.parsed_body).to eq({ "error" => "GARMIN_API_KEY is not set" })
        expect(a_request(:any, /.*/)).not_to have_been_made
        expect_table_unchanged
      end
    end

    [ "test-personal\napi-key", "test-personal\rapi-key" ].each do |broken_key|
      it "answers 500 for an API key with a line break without any request (#{broken_key.inspect})" do
        ENV["GARMIN_API_KEY"] = broken_key

        post "/activity_types/sync"

        expect(response).to have_http_status(500)
        expect(response.parsed_body).to eq({ "error" => "GARMIN_API_KEY is invalid" })
        expect(a_request(:any, /.*/)).not_to have_been_made
        expect_table_unchanged
      end
    end

    {
      "rejected token request" => [ -> { stub_token(status: 401, body: "Unauthorized") }, "Garmin authentication failed: HTTP 401" ],
      "invalid token" => [ -> { stub_token(body: "not-a-jwt") }, "Garmin authentication failed: invalid token" ],
      "failed activity types request" => [ -> { stub_token; stub_activity_types(status: 500, body: "Error") }, "Garmin activity types request failed: HTTP 500" ],
      "body not a JSON array" => [ -> { stub_token; stub_activity_types(body: '{"key":"running"}') }, "Garmin activity types request failed: HTTP 200" ],
      "timeout" => [ -> { stub_token; stub_request(:get, activity_types_url).to_raise(Net::ReadTimeout) }, "Garmin request failed: Faraday::TimeoutError" ],
      "connection failure" => [ -> { stub_request(:post, token_url).to_raise(Errno::ECONNREFUSED) }, "Garmin request failed: Faraday::ConnectionFailed" ]
    }.each do |scenario, (stub_scenario, message)|
      it "answers 502 with the Garmin failure message and leaves the table unchanged (#{scenario})" do
        instance_exec(&stub_scenario)

        post "/activity_types/sync"

        expect(response).to have_http_status(502)
        expect(response.parsed_body).to eq({ "error" => message })
        expect_table_unchanged
      end
    end

    {
      "element not an object" => [ "cycling" ],
      "missing key" => [ { "parent" => "running" } ],
      "empty key" => [ { "key" => "" } ],
      "key not a string" => [ { "key" => 1 } ],
      "parent not a string" => [ { "key" => "trail_running", "parent" => 1 } ],
      "repeated key" => [ { "key" => "cycling" }, { "key" => "cycling", "parent" => "running" } ]
    }.each do |scenario, invalid_elements|
      it "answers 502 for an invalid activity types list and writes nothing (#{scenario})" do
        stub_token
        stub_activity_types(body: ([ { "key" => "swimming" } ] + invalid_elements).to_json)

        post "/activity_types/sync"

        expect(response).to have_http_status(502)
        expect(response.parsed_body).to eq({ "error" => "Garmin activity types response is invalid" })
        expect_table_unchanged
      end
    end
  end

  {
    "success" => -> { stub_token; stub_activity_types },
    "rejected token" => -> { stub_token(status: 401, body: "bad key #{api_key}") },
    "failed activity types" => -> { stub_token; stub_activity_types(status: 403, body: access_token) },
    "invalid list" => -> { stub_token; stub_activity_types(body: [ { "key" => access_token, "parent" => 1 } ].to_json) },
    "timeout" => -> { stub_token; stub_request(:get, activity_types_url).to_timeout }
  }.each do |scenario, stub_scenario|
    it "keeps the API key and the bearer token out of the response and the Rails log on #{scenario}" do
      instance_exec(&stub_scenario)
      log = StringIO.new
      log_capture = ActiveSupport::Logger.new(log)
      Rails.logger.broadcast_to(log_capture)

      begin
        post "/activity_types/sync"
      ensure
        Rails.logger.stop_broadcasting_to(log_capture)
      end

      expect(log.string).to include("/activity_types/sync")
      expect(response.body + log.string).not_to include(api_key)
      expect(response.body + log.string).not_to include(access_token)
    end
  end
end
