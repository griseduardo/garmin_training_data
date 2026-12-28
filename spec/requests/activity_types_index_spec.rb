require "rails_helper"

RSpec.describe "GET /activity_types", type: :request do
  it "lists the stored activity types ordered by key" do
    create(:activity_type, key: "trail_running", parent_key: "running")
    create(:activity_type, key: "running")
    create(:activity_type, key: "bikeToRunTransition_v2", parent_key: "other")

    get "/activity_types"

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq(
      [
        { "key" => "bikeToRunTransition_v2", "parent_key" => "other" },
        { "key" => "running", "parent_key" => nil },
        { "key" => "trail_running", "parent_key" => "running" }
      ]
    )
  end

  it "lists every activity type when with_activities is false" do
    running = create(:activity_type, key: "running")
    create(:activity_type, key: "trail_running", parent_key: "running")
    create(:activity_type, key: "cycling")
    create(:activity, activity_id: 21_000_000_001, activity_type_id: running.id)

    get "/activity_types", params: { with_activities: "false" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq(
      [
        { "key" => "cycling", "parent_key" => nil },
        { "key" => "running", "parent_key" => nil },
        { "key" => "trail_running", "parent_key" => "running" }
      ]
    )
  end

  it "lists an empty array when no activity type is stored" do
    get "/activity_types"

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq([])
  end

  it "lists the activity types without any HTTP request" do
    create(:activity_type, key: "running")

    get "/activity_types"

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq([ { "key" => "running", "parent_key" => nil } ])
    expect(a_request(:any, /.*/)).not_to have_been_made
  end

  it "lists only the activity types that have activities" do
    running = create(:activity_type, key: "running")
    trail_running = create(:activity_type, key: "trail_running", parent_key: "running")
    create(:activity_type, key: "cycling")
    create(:activity, activity_id: 21_000_000_001, activity_type_id: running.id)
    create(:activity, activity_id: 21_000_000_002, activity_type_id: running.id)
    create(:activity, activity_id: 21_000_000_003, activity_type_id: trail_running.id)

    get "/activity_types", params: { with_activities: "true" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq(
      [
        { "key" => "running", "parent_key" => nil },
        { "key" => "trail_running", "parent_key" => "running" }
      ]
    )
  end

  it "lists only the child activity type when only the child has activities" do
    create(:activity_type, key: "running")
    trail_running = create(:activity_type, key: "trail_running", parent_key: "running")
    create(:activity, activity_id: 21_000_000_001, activity_type_id: trail_running.id)

    get "/activity_types", params: { with_activities: "true" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq([ { "key" => "trail_running", "parent_key" => "running" } ])
  end

  it "lists every activity type when no activity is stored" do
    create(:activity_type, key: "trail_running", parent_key: "running")
    create(:activity_type, key: "running")
    create(:activity_type, key: "cycling")

    get "/activity_types", params: { with_activities: "true" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq(
      [
        { "key" => "cycling", "parent_key" => nil },
        { "key" => "running", "parent_key" => nil },
        { "key" => "trail_running", "parent_key" => "running" }
      ]
    )
  end

  [ "yes", "TRUE", "1", "" ].each do |value|
    it "answers 400 for an invalid with_activities value #{value.inspect}" do
      create(:activity_type, key: "running")

      get "/activity_types", params: { with_activities: value }

      expect(response).to have_http_status(400)
      expect(response.parsed_body).to eq({ "error" => "with_activities must be true or false" })
    end
  end

  it "lists the activity types with activities without any HTTP request" do
    running = create(:activity_type, key: "running")
    create(:activity, activity_id: 21_000_000_001, activity_type_id: running.id)

    get "/activity_types", params: { with_activities: "true" }

    expect(response).to have_http_status(200)
    expect(response.parsed_body).to eq([ { "key" => "running", "parent_key" => nil } ])
    expect(a_request(:any, /.*/)).not_to have_been_made
  end
end
