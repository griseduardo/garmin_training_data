class ActivityTypesController < ApplicationController
  rescue_from(*Garmin::FailureMessage::ERRORS) do |error|
    render json: { error: Garmin::FailureMessage.for(error) }, status: :bad_gateway
  end

  rescue_from Garmin::ActivityTypesSync::InvalidResponseError do
    render json: { error: "Garmin activity types response is invalid" }, status: :bad_gateway
  end

  WITH_ACTIVITIES_VALUES = { nil => false, "false" => false, "true" => true }.freeze

  def index
    return render(json: { error: "with_activities must be true or false" }, status: :bad_request) unless WITH_ACTIVITIES_VALUES.key?(params[:with_activities])

    render json: listed_activity_types.order(:key).select(:key, :parent_key).map { |activity_type| activity_type.slice(:key, :parent_key) }
  end

  def sync
    api_key = ENV["GARMIN_API_KEY"]
    api_key_problem = Garmin::FailureMessage.for_api_key(api_key)
    return render(json: { error: api_key_problem }, status: :internal_server_error) if api_key_problem

    client = Garmin::Client.new(api_key: api_key)
    render json: { synced: Garmin::ActivityTypesSync.new(client: client).call }
  end

  private

  def listed_activity_types
    return ActivityType.all unless WITH_ACTIVITIES_VALUES[params[:with_activities]] && Activity.exists?

    ActivityType.with_activities
  end
end
