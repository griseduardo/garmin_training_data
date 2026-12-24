require "rails_helper"

RSpec.describe "Health check", type: :request do
  it "responds to GET /up with HTTP status 200" do
    get "/up"

    expect(response).to have_http_status(200)
  end
end
