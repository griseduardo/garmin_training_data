namespace :garmin do
  desc "Check the connection to the Garmin Connect Personal API by listing the activity types"
  task check_connection: :environment do
    exit Garmin::ConnectionCheck.new(api_key: ENV["GARMIN_API_KEY"], output: $stdout).call
  end

  desc "Record every Garmin activity type, then every Garmin activity"
  task sync: :environment do
    exit Garmin::AccountSync.new(api_key: ENV["GARMIN_API_KEY"], output: $stdout).call
  end

  desc "Record every Garmin activity type and activity when no activity type is stored yet"
  task first_start_sync: :environment do
    exit 0 if ActivityType.exists?

    exit Garmin::AccountSync.new(api_key: ENV["GARMIN_API_KEY"], output: $stdout).call
  end
end
