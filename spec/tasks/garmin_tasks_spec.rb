require "rails_helper"
require "rake"

RSpec.describe "garmin rake tasks" do
  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?("garmin:sync")
  end

  it "defines garmin:sync and garmin:first_start_sync and no garmin:check_connection" do
    expect(Rake::Task.task_defined?("garmin:sync")).to be(true)
    expect(Rake::Task.task_defined?("garmin:first_start_sync")).to be(true)
    expect(Rake::Task.task_defined?("garmin:check_connection")).to be(false)
  end

  it "holds no Garmin::ConnectionCheck class" do
    expect(Rails.root.join("app/services/garmin/connection_check.rb")).not_to exist
    expect(Garmin.const_defined?(:ConnectionCheck)).to be(false)
  end
end
