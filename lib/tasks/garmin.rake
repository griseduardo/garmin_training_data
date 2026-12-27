namespace :garmin do
  desc "Check the connection to the Garmin Connect Personal API by listing the activity types"
  task check_connection: :environment do
    exit Garmin::ConnectionCheck.new(api_key: ENV["GARMIN_API_KEY"], output: $stdout).call
  end

  desc "Record every Garmin activity type, then every Garmin activity"
  task sync: :environment do
    exit Garmin::AccountSync.new(api_key: ENV["GARMIN_API_KEY"], output: $stdout).call
  end
end
