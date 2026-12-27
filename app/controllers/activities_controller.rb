class ActivitiesController < ApplicationController
  def sync
    client = Garmin::Client.new(api_key: ENV["GARMIN_API_KEY"])
    sync = Garmin::ActivitiesSync.new(client: client, activity_type: params[:activityType], activity_sub_type: params[:activitySubType])
    render json: sync.call
  end
end
