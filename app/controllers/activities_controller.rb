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

  def sync
    return render(json: { error: "activityType is required" }, status: :bad_request) if params[:activityType].blank?

    api_key = ENV["GARMIN_API_KEY"]
    api_key_problem = Garmin::FailureMessage.for_api_key(api_key)
    return render(json: { error: api_key_problem }, status: :internal_server_error) if api_key_problem

    client = Garmin::Client.new(api_key: api_key)
    sync = Garmin::ActivitiesSync.new(client: client, activity_type: params[:activityType], activity_sub_type: params[:activitySubType])
    render json: sync.call
  end
end
