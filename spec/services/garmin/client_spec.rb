require "rails_helper"

RSpec.describe Garmin::Client do
  include ActiveSupport::Testing::TimeHelpers

  let(:api_key) { "test-personal-api-key" }
  let(:access_token) { jwt }
  let(:cache_key) { "garmin/access_token/#{Digest::SHA256.hexdigest(api_key)}" }
  let(:token_url) { "https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token" }
  let(:activity_types_url) { "https://personal.connectapi.garmin.com/activity-service/activity/activityTypes/simple" }
  let(:activity_types) { [ { "key" => "running" }, { "key" => "trail_running", "parent" => "running" }, { "key" => "cycling" } ] }

  around do |example|
    original_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    example.run
  ensure
    Rails.cache = original_cache
  end

  def client
    described_class.new(api_key: api_key)
  end

  def base64url(text)
    Base64.urlsafe_encode64(text, padding: false)
  end

  def jwt_with_payload(payload)
    [ { "alg" => "RS256", "typ" => "JWT" }.to_json, payload, "signature" ].map { |part| base64url(part) }.join(".")
  end

  def jwt(expires_at: 24.hours.from_now)
    jwt_with_payload({ "exp" => expires_at.to_i }.to_json)
  end

  def stub_token(body: "#{access_token}\n", status: 200)
    stub_request(:post, token_url).to_return(status: status, body: body)
  end

  def stub_activity_types(body: activity_types.to_json, status: 200)
    stub_request(:get, activity_types_url).to_return(status: status, body: body, headers: { "Content-Type" => "application/json" })
  end

  def stub_activity_types_for(token, status:)
    stub_request(:get, activity_types_url)
      .with(headers: { "Authorization" => "Bearer #{token}" })
      .to_return(status: status, body: activity_types.to_json, headers: { "Content-Type" => "application/json" })
  end

  def fetch_activity_types
    client.activity_types
  rescue *Garmin::FailureMessage::ERRORS => error
    error
  end

  it "sends the API key to the Garmin token endpoint and to no other URL" do
    stub_token
    stub_activity_types

    expect(client.activity_types).to eq(activity_types)

    expect(a_request(:post, token_url).with(headers: { "Authorization" => "ApiKey #{api_key}" })).to have_been_made.once
    expect(a_request(:get, activity_types_url).with { |request| request.headers.values.none? { |value| value.include?(api_key) } }).to have_been_made.once
  end

  it "requests the activity types with the stripped token as bearer and JSON accept" do
    stub_token(body: "  #{access_token}\n")
    stub_activity_types

    client.activity_types

    expect(
      a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{access_token}", "Accept" => "application/json" })
    ).to have_been_made.once
  end

  it "requests a token with the API key and stores it under the key digest when the cache is empty" do
    stub_token
    stub_activity_types

    client.activity_types

    expect(a_request(:post, token_url).with(headers: { "Authorization" => "ApiKey #{api_key}" })).to have_been_made.once
    expect(Rails.cache.read(cache_key)).to eq(access_token)
  end

  it "expires the cached token one hour before its exp" do
    expires_at = Time.current.change(usec: 0) + 24.hours
    first_token = jwt(expires_at: expires_at)
    second_token = jwt(expires_at: expires_at + 24.hours)
    stub_request(:post, token_url).to_return({ body: first_token }, { body: second_token })
    stub_activity_types

    client.activity_types
    travel_to(expires_at - 1.hour - 1.second) { client.activity_types }

    expect(a_request(:post, token_url)).to have_been_made.once
    expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{first_token}" })).to have_been_made.twice

    travel_to(expires_at - 1.hour) { client.activity_types }

    expect(a_request(:post, token_url)).to have_been_made.twice
    expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{second_token}" })).to have_been_made.once
  end

  it "reuses the cached token as bearer without a token request" do
    cached_token = jwt(expires_at: 12.hours.from_now)
    Rails.cache.write(cache_key, cached_token)
    stub_token
    stub_activity_types

    expect(client.activity_types).to eq(activity_types)

    expect(a_request(:post, token_url)).not_to have_been_made
    expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{cached_token}" })).to have_been_made.once
  end

  {
    "not three segments" => -> { "not-a-jwt" },
    "payload not JSON" => -> { [ base64url("{}"), base64url("not json"), base64url("signature") ].join(".") },
    "payload not an object" => -> { jwt_with_payload("[1]") },
    "no exp" => -> { jwt_with_payload({ "sub" => "user" }.to_json) },
    "exp not a number" => -> { jwt_with_payload({ "exp" => 24.hours.from_now.to_i.to_s }.to_json) },
    "exp in the past" => -> { jwt(expires_at: 1.second.ago) }
  }.each do |label, build_token|
    it "raises InvalidTokenError for a token that is not a JWT with a future exp without caching it (#{label})" do
      stub_token(body: instance_exec(&build_token))
      stub_activity_types

      expect(fetch_activity_types).to be_a(Garmin::Client::InvalidTokenError)

      expect(Rails.cache.exist?(cache_key)).to be(false)
      expect(a_request(:get, activity_types_url)).not_to have_been_made
    end
  end

  [ 1.hour, 30.minutes ].each do |time_left|
    it "uses a token with one hour or less left without caching it (#{time_left.inspect})" do
      freeze_time
      short_lived_token = jwt(expires_at: Time.current + time_left)
      stub_token(body: short_lived_token)
      stub_activity_types

      expect(client.activity_types).to eq(activity_types)

      expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{short_lived_token}" })).to have_been_made.once
      expect(Rails.cache.exist?(cache_key)).to be(false)
    end
  end

  it "replaces a cached token rejected with 401 and repeats the call once" do
    revoked_token = jwt(expires_at: 12.hours.from_now)
    Rails.cache.write(cache_key, revoked_token)
    stub_token
    stub_activity_types_for(revoked_token, status: 401)
    stub_activity_types_for(access_token, status: 200)

    expect(client.activity_types).to eq(activity_types)

    expect(a_request(:post, token_url)).to have_been_made.once
    expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{revoked_token}" })).to have_been_made.once
    expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{access_token}" })).to have_been_made.once
    expect(Rails.cache.read(cache_key)).to eq(access_token)
  end

  {
    "with an empty cache" => { cached_token: false, activity_types_requests: 1 },
    "after a cached token was rejected" => { cached_token: true, activity_types_requests: 2 }
  }.each do |scenario, setup|
    it "raises RequestError with status 401 on a fresh token and deletes it from the cache (#{scenario})" do
      revoked_token = jwt(expires_at: 12.hours.from_now)
      Rails.cache.write(cache_key, revoked_token) if setup[:cached_token]
      stub_token
      stub_activity_types_for(revoked_token, status: 401)
      stub_activity_types_for(access_token, status: 401)

      error = fetch_activity_types

      expect(error).to be_a(Garmin::Client::RequestError)
      expect(error.status).to eq(401)
      expect(a_request(:post, token_url)).to have_been_made.once
      expect(a_request(:get, activity_types_url)).to have_been_made.times(setup[:activity_types_requests])
      expect(Rails.cache.exist?(cache_key)).to be(false)
    end
  end

  [ 401, 403 ].each do |status|
    it "raises AuthenticationError for a token request answered #{status}, requests no activity types and caches no token" do
      stub_token(status: status, body: "Rejected")
      stub_activity_types

      error = fetch_activity_types

      expect(error).to be_a(Garmin::Client::AuthenticationError)
      expect(error.status).to eq(status)
      expect(a_request(:get, activity_types_url)).not_to have_been_made
      expect(Rails.cache.exist?(cache_key)).to be(false)
    end
  end

  it "waits at most 30 seconds to connect and to read each response" do
    stub_token
    stub_activity_types
    http_connections = []
    allow(Net::HTTP).to receive(:new).and_wrap_original do |original, *arguments|
      original.call(*arguments).tap { |http| http_connections << http }
    end

    client.activity_types

    timeouts = http_connections.map { |http| { open_timeout: http.open_timeout, read_timeout: http.read_timeout } }
    expect(timeouts).to eq([ { open_timeout: 30, read_timeout: 30 } ] * 2)
  end

  [ "secret-bearer-token\r\nX-Injected: yes", "secret-bearer\ntoken" ].each do |broken_token|
    it "raises before requesting the activity types for a token with a line break (#{broken_token.inspect})" do
      stub_token(body: broken_token)
      stub_activity_types

      expect(fetch_activity_types).to be_a(Garmin::Client::InvalidTokenError)

      expect(a_request(:get, activity_types_url)).not_to have_been_made
    end
  end

  {
    "success" => -> { stub_token; stub_activity_types },
    "rejected token" => -> { stub_token(status: 401, body: "bad key #{api_key}") },
    "failed activity types" => -> { stub_token; stub_activity_types(status: 403, body: access_token) },
    "timeout" => -> { stub_token; stub_request(:get, activity_types_url).to_timeout }
  }.each do |scenario, stub_scenario|
    it "keeps the API key and the bearer token out of the Rails log and the cache keys on #{scenario}" do
      instance_exec(&stub_scenario)
      log = StringIO.new
      original_logger = Rails.logger
      Rails.logger = ActiveSupport::Logger.new(log)
      cache_keys = []
      %i[read write delete].each do |cache_method|
        allow(Rails.cache).to receive(cache_method).and_wrap_original do |original, key, *arguments, **options|
          cache_keys << key
          original.call(key, *arguments, **options)
        end
      end

      fetch_activity_types

      Rails.logger = original_logger
      expect(log.string).not_to include(api_key)
      expect(log.string).not_to include(access_token)
      expect(cache_keys).not_to be_empty
      expect(cache_keys.join("\n")).not_to include(api_key)
      expect(cache_keys.join("\n")).not_to include(access_token)
    end
  end

  it "refuses real HTTP connections to external hosts during the suite" do
    expect { Net::HTTP.get(URI("https://personal.connectapi.garmin.com/")) }.to raise_error(WebMock::NetConnectNotAllowedError)
  end

  it "refuses real HTTP connections through Faraday during the suite" do
    expect { Faraday.get("https://personal.connectapi.garmin.com/") }.to raise_error(WebMock::NetConnectNotAllowedError)
  end

  it "uses no Net::HTTP in the application code" do
    application_files = Dir[Rails.root.join("{app,lib}/**/*.{rb,rake}")]
    files_using_net_http = application_files.select { |file| File.read(file).match?(%r{Net::HTTP|net/http}) }

    expect(application_files).not_to be_empty
    expect(files_using_net_http).to be_empty
  end
end
