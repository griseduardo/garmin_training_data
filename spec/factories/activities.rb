FactoryBot.define do
  factory :activity do
    sequence(:activity_id) { |number| 21_000_000_000 + number }
    activity_type_id { association(:activity_type).id }
  end
end
