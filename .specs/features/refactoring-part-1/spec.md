# Refactoring Part 1 Specification

**Approved**: 2026-12-28 - user: "Aprovo a spec"

## Problem Statement

The specs build their records with `ActivityType.create!` and `Activity.create!` (48 calls in 8 files), and both controllers repeat the same `rescue_from` for the Garmin failures. Issue #25 moves the test data to FactoryBot and the common `rescue_from` to `ApplicationController`, with no change in what any endpoint answers.

## Goals

- [ ] Every record a spec needs is built by a FactoryBot factory.
- [ ] The `rescue_from` shared by the controllers is declared once, in `ApplicationController`.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Moving the controller-specific `rescue_from` (`InvalidResponseError` of each sync, `RejectedFilterError`, `UnrecordedActivityTypeError`) | Q1: only the handler both controllers repeat moves |
| The repeated API key check (`Garmin::FailureMessage.for_api_key` answering 500) in both `sync` actions | Q2: it is not a `rescue_from` |
| Adding `belongs_to` or any validation to the models | Q4: it would change the errors the model specs expect |
| Changing `upsert_all` or any record creation in the application code | Q5: the issue scopes the specs |
| Any change to the responses of the endpoints | Issue #25 is a refactoring |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | An endpoint changes the status or the message of an error | REF-06, REF-07 |
| N2 | A test is removed, skipped or loses assertions to pass | REF-05 |
| N3 | A factory fills a column a test expected to be null | REF-03 |

## External behavior

None - the refactoring touches the specs and the controllers' error handling; the Garmin calls stay stubbed by WebMock and unchanged.

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Baseline of the suite | 181 examples, counted with `rspec --dry-run` at `47d3367` | REF-05 needs a concrete number | y - follows from Q7 |

**Open questions:** none - all resolved or logged above.

## Answers

The reply to Q1-Q7 was "Aceito todas":

- Q1 Only the `rescue_from` of `Garmin::FailureMessage::ERRORS` (502 with the Garmin failure message) moves to `ApplicationController`; the controller-specific ones stay: "Aceito todas" - criteria REF-04, REF-06, REF-07; Out of Scope (controller-specific `rescue_from`)
- Q2 The repeated API key check stays out of scope: "Aceito todas" - Out of Scope (API key check)
- Q3 Gem `factory_bot_rails` in the `:development, :test` group, factories in `spec/factories/`, `FactoryBot::Syntax::Methods` included in `rails_helper`: "Aceito todas" - criteria REF-01
- Q4 Factory `activity_type` with a sequenced `key` and a null `parent_key`; factory `activity` with a sequenced `activity_id`, the `activity_type_id` of a created activity type and every other column null; no change to the models: "Aceito todas" - criteria REF-03; Out of Scope (`belongs_to`)
- Q5 Every `create!` under `spec/` is replaced, the database-constraint model specs included, keeping the error they expect; `upsert_all` in the app is unchanged: "Aceito todas" - criteria REF-02, REF-05; Out of Scope (application code)
- Q6 What must never happen, N1 to N3: "Aceito todas" - criteria REF-03, REF-05, REF-06, REF-07
- Q7 Medium scope, two implicit slices (S1 FactoryBot and the specs; S2 `rescue_from` in `ApplicationController`), no design.md, each requirement proven by a check, the suite green with the 181 examples of `47d3367`: "Aceito todas" - criteria REF-01 to REF-07; checks C1 to C11

## User Stories

### P1: Test data built by FactoryBot ⭐ MVP

**User Story**: As the developer of garmin_training_data, I want the specs to build their records with factories so that a new column or rule changes one factory, not every spec.

**Why P1**: Issue #25, first and second acceptance criteria.

**Acceptance Criteria** (each line is one EARS pattern, and starts with its requirement ID):

1. **REF-01** The Gemfile SHALL declare `factory_bot_rails` in the `:development, :test` group, and `spec/rails_helper.rb` SHALL include `FactoryBot::Syntax::Methods` in the RSpec configuration.
2. **REF-02** The files under `spec/` SHALL hold no call to `ActivityType.create`, `ActivityType.create!`, `Activity.create` or `Activity.create!`.
3. **REF-03** WHEN `create(:activity_type)` and `create(:activity)` are called with no attributes THEN the system SHALL store an activity type with a key unique among activity types and a null `parent_key`, and an activity with an `activity_id` unique among activities, the `activity_type_id` of a newly stored activity type, and null in every other Garmin column.
4. **REF-05** WHEN the RSpec suite runs in the test environment THEN the system SHALL report zero failures, zero pending examples and at least the 181 examples of `47d3367`.

**Independent Test**: `grep -rnE '\b(Activity|ActivityType)\.create' spec` prints nothing, and the suite passes.

---

### P1: Garmin failures handled once ⭐ MVP

**User Story**: As the developer, I want the Garmin failure handling declared once so that a new controller answers Garmin failures the same way without repeating it.

**Why P1**: Issue #25, third and fourth acceptance criteria.

**Acceptance Criteria**:

1. **REF-04** The `ApplicationController` SHALL declare `rescue_from(*Garmin::FailureMessage::ERRORS)`, and neither `ActivitiesController` nor `ActivityTypesController` SHALL declare it.
2. **REF-06** IF a Garmin request fails with one of `Garmin::FailureMessage::ERRORS` during `POST /activities/sync` or `POST /activity_types/sync` THEN the system SHALL respond 502 with `{"error": <Garmin::FailureMessage.for(error)>}`, as before the change.
3. **REF-07** IF Garmin rejects the filters, an activity's type is not recorded, or a Garmin response is invalid THEN the system SHALL respond with the status and message each controller gave before the change: 422 `Garmin rejected the activity type or subtype`, 422 with the error message, 502 `Garmin activities response is invalid`, 502 `Garmin activity types response is invalid`.

**Independent Test**: With the token request stubbed to fail, `POST /activity_types/sync` and `POST /activities/sync?activityType=running` each answer 502 with the Garmin failure message.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/25 - the scope and the acceptance criteria
- `app/controllers/activities_controller.rb`, `app/controllers/activity_types_controller.rb` - the `rescue_from` declared today
- `db/schema.rb` - the columns and constraints the factories fill

## Checks

Each check is one command run alone at the repository root, judged by its exit code, with Docker running.

**C1** - factory_bot_rails is declared and its methods are included (REF-01)
Proof: `grep -q 'gem "factory_bot_rails"' Gemfile && grep -q 'config.include FactoryBot::Syntax::Methods' spec/rails_helper.rb && docker compose run --rm --no-deps web ruby -rbundler -e 'exit(Bundler.definition.dependencies.find { |d| d.name == "factory_bot_rails" }&.groups&.sort == %i[development test] ? 0 : 1)'`

**C2** - No spec creates a record without FactoryBot (REF-02)
Proof: `! grep -rnE '\b(Activity|ActivityType)\.create\b' spec`

**C3** - The factories fill only the key, the activity id and the activity type (REF-03)
Proof: run rspec | builds an activity type and an activity with only their required columns

**C4** - The suite passes with at least 181 examples and none pending (REF-05)
Proof: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format progress" | tee /dev/stderr | grep -qE '^(18[1-9]|19[0-9]|[2-9][0-9]{2}) examples, 0 failures$'`

**C5** - The Garmin failure `rescue_from` lives only in ApplicationController (REF-04)
Proof: `grep -q 'rescue_from(\*Garmin::FailureMessage::ERRORS)' app/controllers/application_controller.rb && ! grep -q 'Garmin::FailureMessage::ERRORS' app/controllers/activities_controller.rb app/controllers/activity_types_controller.rb`

**C6** - The activities sync answers 502 with the Garmin failure message (REF-06)
Proof: run rspec | answers 502 with the Garmin failure message and records no activity

**C7** - The activity types sync answers 502 with the Garmin failure message (REF-06)
Proof: run rspec | answers 502 with the Garmin failure message and leaves the table unchanged

**C8** - Rejected filters still answer 422 (REF-07)
Proof: run rspec | answers 422 when Garmin rejects the filters on the first page

**C9** - An unrecorded activity type still answers 422 (REF-07)
Proof: run rspec | answers 422 for an activity whose type is not recorded and writes nothing

**C10** - An invalid activities response still answers 502 (REF-07)
Proof: run rspec | answers 502 for an invalid activity on a later page and writes nothing

**C11** - An invalid activity types response still answers 502 (REF-07)
Proof: run rspec | answers 502 for an invalid activity types list and writes nothing

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`
