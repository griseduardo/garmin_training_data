FactoryBot.define do
  factory :activity_type do
    sequence(:key) { |number| "activity_type_#{number}" }
  end
end
