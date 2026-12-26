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
end
