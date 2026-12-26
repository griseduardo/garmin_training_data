class ActivityTypesController < ApplicationController
  rescue_from(*Garmin::FailureMessage::ERRORS) do |error|
    render json: { error: Garmin::FailureMessage.for(error) }, status: :bad_gateway
  end

  rescue_from Garmin::ActivityTypesSync::InvalidResponseError do
    render json: { error: "Garmin activity types response is invalid" }, status: :bad_gateway
  end

  def index
    render json: ActivityType.order(:key).select(:key, :parent_key).map { |activity_type| activity_type.slice(:key, :parent_key) }
  end

  def sync
    api_key = ENV["GARMIN_API_KEY"]
    api_key_problem = Garmin::FailureMessage.for_api_key(api_key)
    return render(json: { error: api_key_problem }, status: :internal_server_error) if api_key_problem

    client = Garmin::Client.new(api_key: api_key)
    render json: { synced: Garmin::ActivityTypesSync.new(client: client).call }
  end
end
