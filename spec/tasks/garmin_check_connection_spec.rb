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

  it "refuses real HTTP connections to external hosts during the suite" do
    expect { Net::HTTP.get(URI("https://personal.connectapi.garmin.com/")) }.to raise_error(WebMock::NetConnectNotAllowedError)
  end
end
