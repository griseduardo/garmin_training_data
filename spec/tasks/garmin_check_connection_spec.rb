require "rails_helper"
require "rake"

RSpec.describe "bin/rails garmin:check_connection" do
  let(:api_key) { "test-personal-api-key" }
  let(:token_url) { "https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token" }
  let(:activity_types_url) { "https://personal.connectapi.garmin.com/activity-service/activity/activityTypes/simple" }
  let(:activity_types) { [ { "key" => "running" }, { "key" => "trail_running", "parent" => "running" }, { "key" => "cycling" } ] }

  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?("garmin:check_connection")
  end

  around do |example|
    original_key = ENV["GARMIN_API_KEY"]
    ENV["GARMIN_API_KEY"] = api_key
    example.run
  ensure
    ENV["GARMIN_API_KEY"] = original_key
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

  def stub_token(body: "jwt-access-token\n", status: 200)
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
    stub_token(body: "  jwt-access-token\n")
    stub_activity_types

    run_check_connection

    expect(
      a_request(:get, activity_types_url).with(headers: { "Authorization" => "Bearer jwt-access-token", "Accept" => "application/json" })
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
    "success" => -> { stub_token(body: "secret-bearer-token"); stub_activity_types },
    "rejected token" => -> { stub_token(status: 401, body: "bad key #{api_key}") },
    "failed activity types" => -> { stub_token(body: "secret-bearer-token"); stub_activity_types(status: 403, body: "secret-bearer-token") },
    "timeout" => -> { stub_token(body: "secret-bearer-token"); stub_request(:get, activity_types_url).to_timeout }
  }.each do |scenario, stub_scenario|
    it "keeps the API key and the bearer token out of the output and the Rails log on #{scenario}" do
      instance_exec(&stub_scenario)
      log = StringIO.new
      original_logger = Rails.logger
      Rails.logger = ActiveSupport::Logger.new(log)

      output, = run_check_connection

      Rails.logger = original_logger
      expect(output + log.string).not_to include(api_key)
      expect(output + log.string).not_to include("secret-bearer-token")
    end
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
