class ApplicationController < ActionController::API
  rescue_from(*Garmin::FailureMessage::ERRORS) do |error|
    render json: { error: Garmin::FailureMessage.for(error) }, status: :bad_gateway
  end
end
