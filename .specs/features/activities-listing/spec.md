# Activities Listing Specification

**Approved**: 2026-12-28 - user: "Aprovo a spec"

## Problem Statement

The app records the Garmin activities (`POST /activities/sync`) but offers no way to read them. Issue #23 adds a listing of the stored activities, newest first, with an optional filter by activity type (`activity_type_id`).

## Goals

- [ ] `GET /activities` returns every stored activity, newest first.
- [ ] With `activity_type_id`, it returns only the activities of that type, in the same order.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Pagination or a result limit | Q7: not needed, every matching activity is returned |
| Filters other than `activity_type_id` (dates, distance, name) | Issue #23 scopes one filter |
| Exposing the activity type `id` in `GET /activity_types` | Q1: issue #23 changes only the activities |
| Changing `POST /activities/sync` or the stored data | Issue #23 adds a read only |
| Authentication on the endpoint | As in activity-types: the app runs locally for one user |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | With `activity_type_id`, the listing returns an activity of another type | ACTL-03 |
| N2 | The listing without filter leaves out a stored activity | ACTL-01 |
| N3 | The listing sends an HTTP request to Garmin | ACTL-07 |

## External behavior

None - the listing reads only the app database and calls no third party.

## Assumptions & Open Questions

None - every decision was asked and answered; see `## Answers`.

**Open questions:** none - all resolved or logged above.

## Answers

The reply to Q1-Q8 was "Aceito todas":

- Q1 Filter by `activity_type_id`, the `activity_types.id`, with `GET /activity_types` unchanged: "Aceito todas" - criteria ACTL-01, ACTL-03; Out of Scope (exposing the activity type `id`)
- Q2 Response fields, the Garmin fields plus `activity_type_id`, `start_time_local` as `YYYY-MM-DD HH:MM:SS`, no `id`, `created_at`, `updated_at`: "Aceito todas" - criteria ACTL-01
- Q3 Order by `start_time_local` descending, ties by `activity_id` descending: "Aceito todas" - criteria ACTL-02
- Q4 A value other than digits answers 400 `activity_type_id must be an integer`, an id with no activities answers 200 `[]`: "Aceito todas" - criteria ACTL-04, ACTL-05
- Q5 A parent type lists only the activities that reference it, not its children's: "Aceito todas" - criteria ACTL-03
- Q6 What must never happen, N1 to N3: "Aceito todas" - criteria ACTL-01, ACTL-03, ACTL-07
- Q7 No pagination, every matching activity is returned: "Aceito todas" - criteria ACTL-01, ACTL-03; Out of Scope (pagination)
- Q8 Medium scope, two implicit slices (S1 listing without filter and its order; S2 filter and invalid value), request specs with WebMock, test names without IDs, each requirement proven by a check: "Aceito todas" - criteria ACTL-01 to ACTL-07; checks C1 to C7

## User Stories

### P1: List every stored activity ⭐ MVP

**User Story**: As the developer of garmin_training_data, I want to list the stored activities, newest first, so that I read my training data from the app.

**Why P1**: Issue #23, first, third and fourth acceptance criteria.

**Acceptance Criteria**:

1. **ACTL-01** WHEN `GET /activities` is called without `activity_type_id` THEN the system SHALL respond 200 with a JSON array holding one object per stored activity with the keys `activity_id`, `activity_name`, `description`, `start_time_local` (`YYYY-MM-DD HH:MM:SS`), `distance`, `duration`, `elevation_gain`, `elevation_loss`, `average_speed`, `max_speed`, `calories`, `average_hr`, `max_hr`, `is_pr`, `type_id`, `type_key`, `parent_type_id` and `activity_type_id`, null for an empty column.
2. **ACTL-02** WHEN `GET /activities` responds 200 THEN the system SHALL order the array by `start_time_local` descending, and activities with the same `start_time_local` by `activity_id` descending.
3. **ACTL-06** WHILE no activity is stored, WHEN `GET /activities` is called without `activity_type_id` THEN the system SHALL respond 200 with `[]`.
4. **ACTL-07** WHEN `GET /activities` is called with or without `activity_type_id` THEN the system SHALL send no HTTP request.

**Independent Test**: With three activities stored, `GET /activities` answers the three, the most recent `start_time_local` first.

---

### P1: Filter the activities by type ⭐ MVP

**User Story**: As the developer, I want to list only the activities of one type so that I read one sport at a time.

**Why P1**: Issue #23, second acceptance criterion.

**Acceptance Criteria**:

1. **ACTL-03** WHEN `GET /activities?activity_type_id=<id>` is called THEN the system SHALL respond 200 with only the stored activities whose `activity_type_id` equals `<id>`, with the keys of ACTL-01 and the order of ACTL-02; activities of a child type of `<id>` are not included.
2. **ACTL-04** WHEN `GET /activities?activity_type_id=<id>` is called and no stored activity references `<id>` THEN the system SHALL respond 200 with `[]`.
3. **ACTL-05** IF `activity_type_id` is present and is not a string of digits THEN `GET /activities` SHALL respond 400 with `{"error": "activity_type_id must be an integer"}`.

**Independent Test**: With two `running` activities and one `trail_running` stored, `GET /activities?activity_type_id=<running id>` answers only the two `running` ones, newest first.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/23 - the listing, the optional `activity_type_id` filter, the newest-first order
- `.specs/features/activities/spec.md` - ACTV-01 and ACTV-03, the stored columns and how `start_time_local` is recorded
- `.specs/features/activity-types-listing/spec.md` - the filter, error style and test convention
- `app/controllers/activity_types_controller.rb` - the listing pattern to follow

## Checks

Each check is one command run alone at the repository root, judged by its exit code, with Docker running.

**C1** - The listing returns every stored activity with its fields (ACTL-01)
Proof: run rspec | lists every stored activity with its Garmin fields

**C2** - The listing orders by start time, newest first (ACTL-02)
Proof: run rspec | orders the activities by start time newest first and ties by activity id

**C3** - The filter returns only the activities of that type (ACTL-03)
Proof: run rspec | lists only the activities of the given activity type

**C4** - A type with no activities answers an empty array (ACTL-04)
Proof: run rspec | lists an empty array for an activity type with no activities

**C5** - An invalid `activity_type_id` answers 400 (ACTL-05)
Proof: run rspec | answers 400 for an invalid activity_type_id

**C6** - No stored activity answers an empty array (ACTL-06)
Proof: run rspec | lists an empty array when no activity is stored

**C7** - The listing sends no HTTP request (ACTL-07)
Proof: run rspec | lists the activities without any HTTP request

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`
