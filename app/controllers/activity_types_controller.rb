class ActivityTypesController < ApplicationController
  def sync
    client = Garmin::Client.new(api_key: ENV["GARMIN_API_KEY"])
    render json: { synced: Garmin::ActivityTypesSync.new(client: client).call }
  end
end
