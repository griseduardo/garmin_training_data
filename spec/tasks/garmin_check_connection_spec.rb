require "rails_helper"
require "rake"

RSpec.describe "bin/rails garmin:check_connection" do
  include ActiveSupport::Testing::TimeHelpers

  let(:api_key) { "test-personal-api-key" }
  let(:access_token) { jwt }
  let(:cache_key) { "garmin/access_token/#{Digest::SHA256.hexdigest(api_key)}" }
  let(:token_url) { "https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token" }
  let(:activity_types_url) { "https://personal.connectapi.garmin.com/activity-service/activity/activityTypes/simple" }
  let(:activity_types) { [ { "key" => "running" }, { "key" => "trail_running", "parent" => "running" }, { "key" => "cycling" } ] }

  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?("garmin:check_connection")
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

  def base64url(text)
    Base64.urlsafe_encode64(text, padding: false)
  end

  def jwt_with_payload(payload)
    [ { "alg" => "RS256", "typ" => "JWT" }.to_json, payload, "signature" ].map { |part| base64url(part) }.join(".")
  end

  def jwt(expires_at: 24.hours.from_now)
    jwt_with_payload({ "exp" => expires_at.to_i }.to_json)
  end

  def run_check_connection
    output = StringIO.new
    original_stdout = $stdout
    $stdout = output
    exit_status = begin
      Rake::Task["garmin:check_connection"].reenable
      Rake::Task["garmin:check_connection"].invoke
      nil
    rescue SystemExit => system_exit
      system_exit.status
    ensure
      $stdout = original_stdout
    end
    [ output.string, exit_status ]
  end

  def stub_token(body: "#{access_token}\n", status: 200)
    stub_request(:post, token_url).to_return(status: status, body: body)
  end

  def stub_activity_types(body: activity_types.to_json, status: 200)
    stub_request(:get, activity_types_url).to_return(status: status, body: body, headers: { "Content-Type" => "application/json" })
  end

  it "sends the API key to the Garmin token endpoint and to no other URL" do
    stub_token
    stub_activity_types

    run_check_connection

    expect(a_request(:post, token_url).with(headers: { "Authorization" => "ApiKey #{api_key}" })).to have_been_made.once
    expect(a_request(:get, activity_types_url).with { |request| request.headers.values.none? { |value| value.include?(api_key) } }).to have_been_made.once
  end

  it "requests the activity types with the stripped token as bearer and JSON accept" do
    stub_token(body: "  #{access_token}\n")
    stub_activity_types

    run_check_connection

    expect(
      a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{access_token}", "Accept" => "application/json" })
    ).to have_been_made.once
  end

  it "prints the number of activity types and exits with status 0" do
    stub_token
    stub_activity_types

    output, exit_status = run_check_connection

    expect(output).to eq("Garmin connection OK: 3 activity types\n")
    expect(exit_status).to eq(0)
  end

  [ nil, "", "   " ].each do |missing_key|
    it "reports a missing API key as #{missing_key.inspect} and exits with status 1 without any request" do
      ENV["GARMIN_API_KEY"] = missing_key

      output, exit_status = run_check_connection

      expect(output).to eq("GARMIN_API_KEY is not set\n")
      expect(exit_status).to eq(1)
      expect(a_request(:any, /.*/)).not_to have_been_made
    end
  end

  it "reports a rejected token request and exits with status 1 without requesting activity types" do
    stub_token(status: 401, body: "Unauthorized")
    stub_activity_types

    output, exit_status = run_check_connection

    expect(output).to eq("Garmin authentication failed: HTTP 401\n")
    expect(exit_status).to eq(1)
    expect(a_request(:get, activity_types_url)).not_to have_been_made
  end

  it "reports a failed activity types request with its status and exits with status 1" do
    stub_token
    stub_activity_types(status: 500, body: "Internal Server Error")

    output, exit_status = run_check_connection

    expect(output).to eq("Garmin activity types request failed: HTTP 500\n")
    expect(exit_status).to eq(1)
  end

  [ '{"key":"running"}', "not json" ].each do |body|
    it "reports an activity types body that is not a JSON array (#{body}) and exits with status 1" do
      stub_token
      stub_activity_types(body: body)

      output, exit_status = run_check_connection

      expect(output).to eq("Garmin activity types request failed: HTTP 200\n")
      expect(exit_status).to eq(1)
    end
  end

  it "reports a request that gets no response in time with the Faraday exception class and exits with status 1" do
    stub_request(:post, token_url).to_raise(Net::ReadTimeout)

    output, exit_status = run_check_connection

    expect(output).to eq("Garmin request failed: Faraday::TimeoutError\n")
    expect(exit_status).to eq(1)
  end

  it "reports a connection failure with the exception class and exits with status 1" do
    stub_token
    stub_request(:get, activity_types_url).to_raise(Errno::ECONNREFUSED)

    output, exit_status = run_check_connection

    expect(output).to eq("Garmin request failed: Faraday::ConnectionFailed\n")
    expect(exit_status).to eq(1)
  end

  it "waits at most 30 seconds to connect and to read each response" do
    stub_token
    stub_activity_types
    http_connections = []
    allow(Net::HTTP).to receive(:new).and_wrap_original do |original, *arguments|
      original.call(*arguments).tap { |http| http_connections << http }
    end

    run_check_connection

    timeouts = http_connections.map { |http| { open_timeout: http.open_timeout, read_timeout: http.read_timeout } }
    expect(timeouts).to eq([ { open_timeout: 30, read_timeout: 30 } ] * 2)
  end

  {
    "success" => -> { stub_token; stub_activity_types },
    "rejected token" => -> { stub_token(status: 401, body: "bad key #{api_key}") },
    "failed activity types" => -> { stub_token; stub_activity_types(status: 403, body: access_token) },
    "timeout" => -> { stub_token; stub_request(:get, activity_types_url).to_timeout }
  }.each do |scenario, stub_scenario|
    it "keeps the API key and the bearer token out of the output, the Rails log and the cache keys on #{scenario}" do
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

      output, = run_check_connection

      Rails.logger = original_logger
      expect(output + log.string).not_to include(api_key)
      expect(output + log.string).not_to include(access_token)
      expect(cache_keys).not_to be_empty
      expect(cache_keys.join("\n")).not_to include(api_key)
      expect(cache_keys.join("\n")).not_to include(access_token)
    end
  end

  it "requests a token with the API key and stores it under the key digest when the cache is empty" do
    stub_token
    stub_activity_types

    run_check_connection

    expect(a_request(:post, token_url).with(headers: { "Authorization" => "ApiKey #{api_key}" })).to have_been_made.once
    expect(Rails.cache.read(cache_key)).to eq(access_token)
  end

  it "reuses the cached token as bearer without a token request" do
    cached_token = jwt(expires_at: 12.hours.from_now)
    Rails.cache.write(cache_key, cached_token)
    stub_token
    stub_activity_types

    output, exit_status = run_check_connection

    expect(output).to eq("Garmin connection OK: 3 activity types\n")
    expect(exit_status).to eq(0)
    expect(a_request(:post, token_url)).not_to have_been_made
    expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{cached_token}" })).to have_been_made.once
  end

  it "expires the cached token one hour before its exp" do
    expires_at = Time.current.change(usec: 0) + 24.hours
    first_token = jwt(expires_at: expires_at)
    second_token = jwt(expires_at: expires_at + 24.hours)
    stub_request(:post, token_url).to_return({ body: first_token }, { body: second_token })
    stub_activity_types

    run_check_connection
    travel_to(expires_at - 1.hour - 1.second) { run_check_connection }

    expect(a_request(:post, token_url)).to have_been_made.once
    expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{first_token}" })).to have_been_made.twice

    travel_to(expires_at - 1.hour) { run_check_connection }

    expect(a_request(:post, token_url)).to have_been_made.twice
    expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{second_token}" })).to have_been_made.once
  end

  {
    "not three segments" => -> { "not-a-jwt" },
    "payload not JSON" => -> { [ base64url("{}"), base64url("not json"), base64url("signature") ].join(".") },
    "payload not an object" => -> { jwt_with_payload("[1]") },
    "no exp" => -> { jwt_with_payload({ "sub" => "user" }.to_json) },
    "exp not a number" => -> { jwt_with_payload({ "exp" => 24.hours.from_now.to_i.to_s }.to_json) },
    "exp in the past" => -> { jwt(expires_at: 1.second.ago) }
  }.each do |label, build_token|
    it "reports a token that is not a JWT with a future exp as invalid without caching it (#{label})" do
      stub_token(body: instance_exec(&build_token))
      stub_activity_types

      output, exit_status = run_check_connection

      expect(output).to eq("Garmin authentication failed: invalid token\n")
      expect(exit_status).to eq(1)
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

      output, exit_status = run_check_connection

      expect(output).to eq("Garmin connection OK: 3 activity types\n")
      expect(exit_status).to eq(0)
      expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{short_lived_token}" })).to have_been_made.once
      expect(Rails.cache.exist?(cache_key)).to be(false)
    end
  end

  def stub_activity_types_for(token, status:)
    stub_request(:get, activity_types_url)
      .with(headers: { "Authorization" => "Bearer #{token}" })
      .to_return(status: status, body: activity_types.to_json, headers: { "Content-Type" => "application/json" })
  end

  it "replaces a cached token rejected with 401 and repeats the call once" do
    revoked_token = jwt(expires_at: 12.hours.from_now)
    Rails.cache.write(cache_key, revoked_token)
    stub_token
    stub_activity_types_for(revoked_token, status: 401)
    stub_activity_types_for(access_token, status: 200)

    output, exit_status = run_check_connection

    expect(output).to eq("Garmin connection OK: 3 activity types\n")
    expect(exit_status).to eq(0)
    expect(a_request(:post, token_url)).to have_been_made.once
    expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{revoked_token}" })).to have_been_made.once
    expect(a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer #{access_token}" })).to have_been_made.once
    expect(Rails.cache.read(cache_key)).to eq(access_token)
  end

  {
    "with an empty cache" => { cached_token: nil, activity_types_requests: 1 },
    "after a cached token was rejected" => { cached_token: :revoked, activity_types_requests: 2 }
  }.each do |scenario, setup|
    it "reports a 401 on a fresh token and deletes it from the cache (#{scenario})" do
      revoked_token = jwt(expires_at: 12.hours.from_now)
      Rails.cache.write(cache_key, revoked_token) if setup[:cached_token]
      stub_token
      stub_activity_types_for(revoked_token, status: 401)
      stub_activity_types_for(access_token, status: 401)

      output, exit_status = run_check_connection

      expect(output).to eq("Garmin activity types request failed: HTTP 401\n")
      expect(exit_status).to eq(1)
      expect(a_request(:post, token_url)).to have_been_made.once
      expect(a_request(:get, activity_types_url)).to have_been_made.times(setup[:activity_types_requests])
      expect(Rails.cache.exist?(cache_key)).to be(false)
    end
  end

  it "reports a rejected token request and leaves the cache without a token" do
    stub_token(status: 403, body: "Forbidden")
    stub_activity_types

    output, exit_status = run_check_connection

    expect(output).to eq("Garmin authentication failed: HTTP 403\n")
    expect(exit_status).to eq(1)
    expect(Rails.cache.exist?(cache_key)).to be(false)
  end

  [ "test-personal\napi-key", "test-personal\rapi-key" ].each do |broken_key|
    it "reports an API key with a line break as invalid and exits with status 1 without any request (#{broken_key.inspect})" do
      ENV["GARMIN_API_KEY"] = broken_key

      output, exit_status = run_check_connection

      expect(output).to eq("GARMIN_API_KEY is invalid\n")
      expect(exit_status).to eq(1)
      expect(a_request(:any, /.*/)).not_to have_been_made
    end
  end

  [ "secret-bearer-token\r\nX-Injected: yes", "secret-bearer\ntoken" ].each do |broken_token|
    it "reports a token with a line break as invalid and exits with status 1 without requesting activity types (#{broken_token.inspect})" do
      stub_token(body: broken_token)
      stub_activity_types

      output, exit_status = run_check_connection

      expect(output).to eq("Garmin authentication failed: invalid token\n")
      expect(exit_status).to eq(1)
      expect(a_request(:get, activity_types_url)).not_to have_been_made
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
