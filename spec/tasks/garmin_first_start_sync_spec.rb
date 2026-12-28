require "rails_helper"
require "rake"
require "open3"

RSpec.describe "first start of the web service" do
  let(:api_key) { "test-personal-api-key" }
  let(:token_url) { "https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token" }
  let(:activity_types_url) { "https://personal.connectapi.garmin.com/activity-service/activity/activityTypes/simple" }
  let(:activities_url) { "https://personal.connectapi.garmin.com/activitylist-service/activities/search/activities" }
  let(:morning_run) do
    {
      "activityId" => 21_000_000_001,
      "activityName" => "Morning Run",
      "startTimeLocal" => "2026-08-31 07:01:18",
      "activityType" => { "typeId" => 1, "typeKey" => "running", "parentTypeId" => 17 }
    }
  end

  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?("garmin:first_start_sync")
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

  def jwt
    [ { "alg" => "RS256" }.to_json, { "exp" => 24.hours.from_now.to_i }.to_json, "signature" ]
      .map { |part| Base64.urlsafe_encode64(part, padding: false) }
      .join(".")
  end

  def run_first_start_sync
    output = StringIO.new
    original_stdout = $stdout
    $stdout = output
    exit_status = begin
      Rake::Task["garmin:first_start_sync"].reenable
      Rake::Task["garmin:first_start_sync"].invoke
      nil
    rescue SystemExit => system_exit
      system_exit.status
    ensure
      $stdout = original_stdout
    end
    [ output.string, exit_status ]
  end

  def stub_garmin
    stub_request(:post, token_url).to_return(body: jwt)
    stub_request(:get, activity_types_url).to_return(body: [ { "key" => "running" } ].to_json)
    stub_request(:get, activities_url).with(query: { "start" => "0", "limit" => "100" }).to_return(body: [ morning_run ].to_json)
  end

  it "runs the Garmin sync when no activity type is stored" do
    stub_garmin

    output, exit_status = run_first_start_sync

    expect(output).to eq("Activity types synced: 1\nActivities: found 1, created 1, updated 0\n")
    expect(exit_status).to eq(0)
    expect(ActivityType.pluck(:key)).to eq([ "running" ])
    expect(Activity.pluck(:activity_id)).to eq([ 21_000_000_001 ])
  end

  it "skips the Garmin sync when activity types are stored" do
    create(:activity_type, key: "walking")
    stub_garmin

    output, exit_status = run_first_start_sync

    expect(output).to eq("")
    expect(exit_status).to eq(0)
    expect(a_request(:any, /.*/)).not_to have_been_made
    expect(ActivityType.pluck(:key)).to eq([ "walking" ])
    expect(Activity.count).to eq(0)
  end

  def run_start_script(sync_status:)
    Dir.mktmpdir do |root|
      FileUtils.mkdir_p(File.join(root, "bin"))
      FileUtils.cp(Rails.root.join("bin/docker-dev-start"), File.join(root, "bin/docker-dev-start"))
      File.write(File.join(root, "bin/rails"), <<~SCRIPT)
        #!/bin/bash
        echo "$*" >> "#{root}/calls.log"
        if [ "$1" = "garmin:first_start_sync" ]; then exit #{sync_status}; fi
      SCRIPT
      FileUtils.chmod(0o755, Dir[File.join(root, "bin/*")])
      _, status = Open3.capture2e(File.join(root, "bin/docker-dev-start"), chdir: "/")
      [ File.read(File.join(root, "calls.log")).lines(chomp: true), status.exitstatus ]
    end
  end

  [ 0, 1 ].each do |sync_status|
    it "starts the server whatever the sync exit status (#{sync_status})" do
      calls, exit_status = run_start_script(sync_status: sync_status)

      expect(calls).to eq([ "db:prepare", "garmin:first_start_sync", "server -b 0.0.0.0" ])
      expect(exit_status).to eq(0)
      expect(File.read(Rails.root.join("Dockerfile.dev")).lines.last.strip).to eq('CMD ["bin/docker-dev-start"]')
      expect(YAML.load_file(Rails.root.join("compose.yaml")).dig("services", "web")).not_to have_key("command")
    end
  end
end
