# Activities Specification

**Approved**: 2026-12-27 - user: "Aprovo a spec"

## Problem Statement

The app stores the Garmin activity types but none of the activities themselves. Issue #17 adds a table of activities and an endpoint that, given an activity type and subtype, fetches every matching activity from `GET /activitylist-service/activities/search/activities` and records them: new activities are created, stored ones are updated when Garmin's values changed. The endpoint may be called many times; it never duplicates an activity.

## Goals

- [ ] One call to the record endpoint leaves the database holding every Garmin activity that matches the filters, one row per `activityId`.
- [ ] A repeated call creates only the activities not yet stored, updates the stored ones whose values changed and never creates a duplicate.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| An endpoint that lists or reads the stored activities | Issue #17 scopes recording only |
| Filters other than `activityType` and `activitySubType` (dates, distance, search, sort) | Issue #17 scopes the two filters |
| Fields beyond the fourteen of issue #17 (cadence, power, splits, comments...) | Issue #17 lists the stored fields |
| Deleting stored activities that Garmin no longer returns | Issue #17 only adds activities |
| Scheduled or automatic recording (job, cron) | The record runs when the endpoint is called, as for activity types |
| Authentication on the endpoint | The app runs locally for one user (activity-types Q4) |
| Retrying a failed Garmin request | A failure is reported, not retried, as in garmin-connection |
| Locking concurrent record calls | The unique index on `activity_id` prevents duplicates |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | Two rows hold the same `activity_id` | ACTV-04, ACTV-05 |
| N2 | A failed record call leaves the table partly written | ACTV-08, ACTV-09, ACTV-10, ACTV-11 |
| N3 | A record call removes a stored activity, or rewrites one whose Garmin values did not change | ACTV-04, ACTV-14 |
| N4 | The value of `GARMIN_API_KEY` or of the bearer token appears in a response body or in a Rails log | ACTV-12 |
| N5 | The test suite makes a real request to Garmin | ACTV-13 |

## External behavior

| Behavior relied on | Verified by | Evidence |
| --- | --- | --- |
| The search takes `activityType` (a parent key) and `activitySubType` (a child key of that parent), `start` (zero-based offset, default 0) and `limit` (default 99), sorted by `startLocal` desc by default | doc | https://developer.garmin.com/gc-developer-program/personal/swagger-docs/, read 2026-12-27 |
| An unknown key, a subtype given as `activityType`, a parent given as `activitySubType` or a subtype of another parent answers 400 with body `{}` | doc + sandbox | swagger, read 2026-12-27; 2026-12-27 `bin/rails runner` through compose with the user's key: `trail_running`/`running` swapped, `running`/`road_cycling` and `no_such_type` all 400 `{}` |
| A valid filter with no matching activity answers 200 `[]`; an offset at or past the end answers 200 `[]` | doc + sandbox | swagger "Returns an empty array when no results are found"; 2026-12-27 run: `running`/`trail_running` 200 `[]`, offsets 344 and 345 of 344 activities 200 `[]` |
| `limit=100` is always accepted; larger limits answer 500 depending on the filter (unfiltered 197 works and 198 fails; `activityType=running` 150 works and 197 fails) | sandbox | 2026-12-27 run |
| Paging with `limit=100` returns every activity once: 344 activities in pages of 100, 100, 100, 44, 344 distinct `activityId` | sandbox | 2026-12-27 run |
| `activityType` alone returns the parent's activities, including activities whose own type is the parent itself (`running` 256, `walking` 51); the user's runs and walks have the parent type, no subtype | sandbox | 2026-12-27 run: type counts `running` 256, `walking` 51, `strength_training` (parent `fitness_equipment`) 37 |
| Each element has `activityType`, always an object with `typeId` (integer), `typeKey` (string) and `parentTypeId` (integer; 17 for the parents `running` and `walking`); `activityId` (integer, up to 11 digits), `activityName` (string), `startTimeLocal` (string `YYYY-MM-DD HH:MM:SS`, no zone), `distance`, `duration`, `averageSpeed`, `calories`, `averageHR`, `maxHR` (numbers), `isPR` (boolean); `description` was absent in all 344; `elevationGain`, `elevationLoss`, `maxSpeed` absent in the 37 strength activities | sandbox | 2026-12-27 runs, types tallied per field over the 344 activities: `activityType` triples `[1, running, 17]` 256, `[9, walking, 17]` 51, `[13, strength_training, 29]` 37 |
| Token exchange, bearer header, 401 handling, 30-second timeouts | test | `spec/requests/activity_types_sync_spec.rb`, through `Garmin::Client` |
| The API has rate limits, numbers not published | doc | https://developer.garmin.com/gc-developer-program/personal/personal-faq/, read 2026-12-24 |

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Q3 consequence: column names | `type_id` (integer), `type_key` (string), `parent_type_id` (integer) | Q2's snake_case rule; `activity_type_id` would read as a key of the `activity_types` table, which holds no Garmin id | y - Q2 accepted ("aceitar de forma geral") |

**Open questions:** none - all resolved or logged above.

## Answers

The reply to Q1-Q9 was "aceitar de forma geral, menos Q3 e Q4", with Q3 and Q4 answered apart:

- Q1 `activityType` required, `activitySubType` optional: "aceitar de forma geral" - criteria ACTV-02, ACTV-07
- Q2 Table `activities`, snake_case columns, only `activity_id` not null: "aceitar de forma geral" - criteria ACTV-01, ACTV-03
- Q3 Store the activity's own type: "registrar no banco: \"activityType\": { \"typeId\": 1, \"typeKey\": \"running\", \"parentTypeId\": 17 }" - criteria ACTV-01, ACTV-03, ACTV-11
- Q4 An activity already stored: "antigos atualizar se houve mudança, novos criar" - criteria ACTV-03, ACTV-04, ACTV-14; N3
- Q10 Add `updated` to the response, asked with the spec as "Aprova a spec com a contagem updated na resposta?": "Aprovo a spec" - criteria ACTV-03, ACTV-14
- Q11 Requirement IDs in the test names, asked after slice S3: "antes remover os ACTV-número dos textos dos testes, depois fazer o commit com a mesma mensagem" - criteria ACTV-01 to ACTV-14, each proven by its test name through checks C2 to C15; Q9 otherwise stands
- Q5 `POST /activities/sync`, 200 `{"found", "created"}`: "aceitar de forma geral" - criteria ACTV-03
- Q6 400 for a missing `activityType`, 422 for Garmin's 400, 500 for the key, 502 for other Garmin failures, nothing written: "aceitar de forma geral" - criteria ACTV-07, ACTV-08, ACTV-09, ACTV-10; N2
- Q7 An invalid element answers 502 and writes nothing: "aceitar de forma geral" - criteria ACTV-11; N2
- Q8 Pages of 100 until a short page, a repeated `activityId` kept once: "aceitar de forma geral" - criteria ACTV-02, ACTV-06
- Q9 Medium scope, three implicit slices, request specs with WebMock and IDs in test names, final check against the real Garmin: "aceitar de forma geral" - criteria ACTV-01 to ACTV-14; check C1

## User Stories

### P1: Record the Garmin activities of a type ⭐ MVP

**User Story**: As the developer of garmin_training_data, I want one endpoint that copies the Garmin activities of a type and subtype into the database so that later features read the training data from the app.

**Why P1**: Issue #17's three acceptance criteria.

**Acceptance Criteria**:

1. **ACTV-01** The database SHALL hold a table `activities` with the columns `activity_id` (bigint, not null), `activity_name` (string), `description` (text), `start_time_local` (datetime), `distance`, `duration`, `elevation_gain`, `elevation_loss`, `average_speed`, `max_speed`, `calories`, `average_hr`, `max_hr` (float), `is_pr` (boolean), `type_id` (integer), `type_key` (string), `parent_type_id` (integer), `created_at` and `updated_at`, and a unique index on `activity_id`.
2. **ACTV-02** WHEN `POST /activities/sync` is called with `activityType` and optionally `activitySubType` THEN the system SHALL request the Garmin search with those values, `start=0` and `limit=100`, and SHALL request the next page with `start` increased by 100 while the last page held 100 activities.
3. **ACTV-03** WHEN `POST /activities/sync` receives the pages of matching activities THEN the system SHALL create one row per `activityId` not yet stored, holding each element's `activityId`, `activityName`, `description`, `startTimeLocal` (same wall-clock date and time), `distance`, `duration`, `elevationGain`, `elevationLoss`, `averageSpeed`, `maxSpeed`, `calories`, `averageHR`, `maxHR`, `isPR`, `activityType.typeId`, `activityType.typeKey` and `activityType.parentTypeId`, with null for an absent field, and respond 200 with `{"found": <distinct activityId returned>, "created": <rows created>, "updated": <rows changed under ACTV-04>}`.
4. **ACTV-04** WHEN `POST /activities/sync` receives an `activityId` already stored and at least one of the values listed in ACTV-03 differs from the row THEN the system SHALL set every column of that row to the element's values, null for an absent field, refresh its `updated_at`, and SHALL NOT create another row.
5. **ACTV-05** IF a row is inserted with an `activity_id` already stored THEN the database SHALL refuse it.
6. **ACTV-06** WHEN two pages of one call hold the same `activityId` THEN the system SHALL record it once, with the values of its first occurrence.
7. **ACTV-07** IF `activityType` is missing or blank THEN `POST /activities/sync` SHALL respond 400 with `{"error": "activityType is required"}` and send no HTTP request.
8. **ACTV-08** IF `GARMIN_API_KEY` is unset or blank, or contains a carriage return or a line feed, THEN `POST /activities/sync` SHALL respond 500 with `{"error": "GARMIN_API_KEY is not set"}` or `{"error": "GARMIN_API_KEY is invalid"}` respectively, send no HTTP request and leave the table unchanged.
9. **ACTV-09** IF the Garmin search of any page answers 400 THEN `POST /activities/sync` SHALL respond 422 with `{"error": "Garmin rejected the activity type or subtype"}` and leave the table unchanged.
10. **ACTV-10** IF the token request or the search of any page fails, times out, answers an invalid token, a status other than 200 and 400, or a body that is not a JSON array THEN `POST /activities/sync` SHALL respond 502 with `{"error": <message>}`, the message being `Garmin activities request failed: HTTP <status>` for the search and the `garmin:check_connection` message for the other failures, and leave the table unchanged.
11. **ACTV-11** IF an element of any page is not an object, has an `activityId` that is not an integer, a `startTimeLocal` that is not a `YYYY-MM-DD HH:MM:SS` string, a number field present and not a number, an `activityName` or `description` present and not a string, an `isPR` present and not a boolean, or an `activityType` that is not an object with an integer `typeId`, a non-empty string `typeKey` and an integer `parentTypeId` THEN `POST /activities/sync` SHALL respond 502 with `{"error": "Garmin activities response is invalid"}` and leave the table unchanged.
12. **ACTV-12** The system SHALL NOT include the value of `GARMIN_API_KEY` or of the bearer token in any response body or Rails log line of `POST /activities/sync`, in success and in every failure of ACTV-07 to ACTV-11.
13. **ACTV-13** WHILE the RSpec suite runs the system SHALL refuse any real HTTP connection to an external host.
14. **ACTV-14** WHEN `POST /activities/sync` receives an `activityId` already stored whose values listed in ACTV-03 all equal the row THEN the system SHALL leave the row unchanged, `updated_at` included, and SHALL NOT count it in `updated`.

**Independent Test**: With Garmin stubbed to return 100 activities then 2, `POST /activities/sync?activityType=running` answers `{"found": 102, "created": 102, "updated": 0}`; a second call with one activity renamed answers `{"found": 102, "created": 0, "updated": 1}`, the table still holds 102 rows and only the renamed one has a new `updated_at`.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/17 - scope, the table's fields, the endpoint, adding only new activities, the three acceptance criteria
- https://developer.garmin.com/gc-developer-program/personal/swagger-docs/ - the search parameters, response and errors
- Sandbox calls of 2026-12-27 through `Garmin::Client` - paging, limits, errors and field shapes
- `.specs/features/activity-types/spec.md` - endpoint shape, error messages, test approach

## Checks

Run alone at the repository root, judged by its exit code, with Docker running.

**C1** - The record endpoint stores the real Garmin activities of a type and a repeated call creates none (ACTV-02, ACTV-03, ACTV-04)
Proof: `docker compose run --rm web bash -c 'bin/rails db:prepare && bin/rails runner "app = Rack::MockRequest.new(Rails.application); call = -> { JSON.parse(app.post(%(/activities/sync?activityType=walking), %(HTTP_HOST) => %(localhost)).body) }; first = call.call; second = call.call; stored = Activity.where(type_key: %(walking)).count; exit(first[%(found)].to_i.positive? && second[%(created)] == 0 && stored >= first[%(found)] ? 0 : 1)"'`

**C2** - The table has the Garmin fields and the unique index on `activity_id` (ACTV-01)
Proof: run rspec | has an activities table with the Garmin fields, timestamps and a unique index on activity_id

**C3** - The record call requests every page of the filters (ACTV-02)
Proof: run rspec | requests pages of 100 from start 0 until a page holds fewer than 100 activities

**C4** - A new activity is stored with its Garmin fields and the counts are answered (ACTV-03)
Proof: run rspec | creates a row per new activity with its Garmin fields and answers the counts

**C5** - A stored activity whose values changed is updated without another row (ACTV-04)
Proof: run rspec | updates every column of a stored activity whose Garmin values changed without creating another row

**C6** - The database refuses a repeated `activity_id` (ACTV-05)
Proof: run rspec | refuses a second row with the same activity_id

**C7** - An activity on two pages is recorded once (ACTV-06)
Proof: run rspec | records once, with its first values, an activity that two pages hold

**C8** - A missing `activityType` answers 400 with no request (ACTV-07)
Proof: run rspec | answers 400 for a missing activityType without any request

**C9** - A missing or broken API key answers 500 with no request (ACTV-08)
Proof: run rspec | answers 500 for a missing or broken API key without any request

**C10** - Garmin's 400 answers 422 and writes nothing (ACTV-09)
Proof: run rspec | answers 422 when Garmin rejects the filters on a later page and writes nothing

**C11** - A Garmin failure answers 502 with its message and writes nothing (ACTV-10)
Proof: run rspec | answers 502 with the Garmin failure message and records no activity

**C12** - An invalid activity answers 502 and writes nothing (ACTV-11)
Proof: run rspec | answers 502 for an invalid activity on a later page and writes nothing

**C13** - The key and the token stay out of the responses and the Rails log (ACTV-12)
Proof: run rspec | keeps the API key and the bearer token out of the activities response and the Rails log

**C14** - The suite refuses real HTTP connections (ACTV-13)
Proof: run rspec | refuses real HTTP connections to external hosts while recording activities

**C15** - An unchanged stored activity is left untouched (ACTV-14)
Proof: run rspec | leaves an unchanged stored activity untouched and does not count it as updated

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`
