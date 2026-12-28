class ActivitiesController < ApplicationController
  rescue_from(*Garmin::FailureMessage::ERRORS) do |error|
    render json: { error: Garmin::FailureMessage.for(error) }, status: :bad_gateway
  end

  rescue_from Garmin::Client::RejectedFilterError do
    render json: { error: "Garmin rejected the activity type or subtype" }, status: :unprocessable_content
  end

  rescue_from Garmin::ActivitiesSync::UnrecordedActivityTypeError do |error|
    render json: { error: error.message }, status: :unprocessable_content
  end

  rescue_from Garmin::ActivitiesSync::InvalidResponseError do
    render json: { error: "Garmin activities response is invalid" }, status: :bad_gateway
  end

  LISTED_COLUMNS = %i[
    activity_id activity_name description start_time_local distance duration elevation_gain elevation_loss
    average_speed max_speed calories average_hr max_hr is_pr type_id type_key parent_type_id activity_type_id
  ].freeze
  START_TIME_FORMAT = "%Y-%m-%d %H:%M:%S".freeze
  ACTIVITY_TYPE_ID_FORMAT = /\A\d+\z/

  def index
    return render(json: { error: "activity_type_id must be an integer" }, status: :bad_request) unless valid_activity_type_id?

    activities = listed_activities.order(start_time_local: :desc, activity_id: :desc).select(*LISTED_COLUMNS)
    render json: activities.map { |activity| listed_attributes(activity) }
  end

  def sync
    return render(json: { error: "activityType is required" }, status: :bad_request) if params[:activityType].blank?

    api_key = ENV["GARMIN_API_KEY"]
    api_key_problem = Garmin::FailureMessage.for_api_key(api_key)
    return render(json: { error: api_key_problem }, status: :internal_server_error) if api_key_problem

    client = Garmin::Client.new(api_key: api_key)
    sync = Garmin::ActivitiesSync.new(client: client, activity_type: params[:activityType], activity_sub_type: params[:activitySubType])
    render json: sync.call
  end

  private

  def valid_activity_type_id?
    !params.key?(:activity_type_id) || ACTIVITY_TYPE_ID_FORMAT.match?(params[:activity_type_id].to_s)
  end

  def listed_activities
    return Activity.all unless params.key?(:activity_type_id)

    Activity.where(activity_type_id: params[:activity_type_id])
  end

  def listed_attributes(activity)
    activity.slice(*LISTED_COLUMNS).merge("start_time_local" => activity.start_time_local&.strftime(START_TIME_FORMAT))
  end
end
