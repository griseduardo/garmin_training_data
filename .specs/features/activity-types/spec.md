# Activity Types Specification

**Approved**: 2026-12-26 - user: "Aprovo a spec"

## Problem Statement

The app reaches the Garmin Connect Personal API but keeps none of its data. Issue #13 brings the Garmin activity types into the app database and serves them from there: one endpoint fetches `GET /activity-service/activity/activityTypes/simple` and records the types, another returns what is recorded. The record endpoint may be called many times; it creates the new types, updates the existing ones and never duplicates a type.

## Goals

- [ ] One call to the record endpoint leaves the database holding every activity type the Garmin API returned, one row per `key`.
- [ ] A repeated call creates no duplicate and leaves each stored type with Garmin's current `parent`.
- [ ] The list endpoint returns the stored types without calling Garmin.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Activities, workouts or any Garmin data set other than the activity types | Issue #13 scopes only the activity types |
| Scheduled or automatic recording (job, cron) | Issue #13: the record runs when the endpoint is called |
| Deleting stored types that Garmin no longer returns | Q3: they are kept |
| Authentication on the two endpoints | Q4: the app runs locally for one user |
| Locking concurrent record calls | Q7: the unique index prevents duplicates, last write wins |
| Retrying a failed Garmin request | A failure is reported, not retried, as in garmin-connection |
| Changing the token reuse of garmin-authentication | The record endpoint uses `Garmin::Client` as it is |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | Two rows hold the same activity type `key` | ATYP-03, ATYP-05 |
| N2 | A failed record call leaves the table partly written or loses a stored type | ATYP-04, ATYP-07, ATYP-08, ATYP-09 |
| N3 | The value of `GARMIN_API_KEY` or of the bearer token appears in a response body or in a Rails log | ATYP-10 |
| N4 | The test suite makes a real request to Garmin | ATYP-14 |

## External behavior

| Behavior relied on | Verified by | Evidence |
| --- | --- | --- |
| `GET /activity-service/activity/activityTypes/simple` answers 200 with a JSON array of objects, each with a string `key` and, for a child type, a string `parent` | sandbox | 2026-12-26: `bin/rails runner` through compose with the user's key: 156 objects, key sets only `["key"]` and `["key", "parent"]`, both values strings |
| Each `key` appears once in the list; every `parent` is the `key` of another listed type; the hierarchy is one level deep | sandbox | 2026-12-26, same run: 156 distinct keys, 16 without `parent`, 14 distinct parents, none missing from the keys, no parent has a parent |
| Keys are at most 34 characters and mostly snake_case, with some camelCase (`bikeToRunTransition_v2`) | sandbox | 2026-12-26, same run |
| Token exchange, bearer header, 401 handling, 30-second timeouts | test | `spec/tasks/garmin_check_connection_spec.rb`, through `Garmin::Client` (garmin-connection, garmin-authentication) |
| The API has rate limits, numbers not published | doc | https://developer.garmin.com/gc-developer-program/personal/personal-faq/, read 2026-12-24 |

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Column type of `key` and `parent_key` | Rails `string` (PostgreSQL `character varying`, no length limit) | Garmin keys are at most 34 characters today; a limit would turn a longer key into a failed record call | y - Q1 "Aceito todas" |

**Open questions:** none - all resolved or logged above.

## Answers

All nine questions were answered at once with the reply "Aceito todas", which accepts each recommendation as written:

- Q1 Table `activity_types` with `key` (string, not null, unique index), `parent_key` (string, null) and timestamps, no foreign key: "Aceito todas" - criteria ATYP-01, ATYP-05; N1
- Q2 `POST /activity_types/sync` answers 200 `{"synced": N}`; `GET /activity_types` answers `[{"key", "parent_key"}]` ordered by `key`: "Aceito todas" - criteria ATYP-02, ATYP-11, ATYP-12
- Q3 A stored type Garmin no longer returns is kept unchanged: "Aceito todas" - criteria ATYP-04; Out of Scope (deleting types)
- Q4 No authentication on the two endpoints: "Aceito todas" - Out of Scope (authentication)
- Q5 500 for a missing or broken key with no request, 502 with the `garmin:check_connection` message for a Garmin failure, table unchanged on every error: "Aceito todas" - criteria ATYP-06, ATYP-07, ATYP-08; N2
- Q6 An invalid element or a repeated `key` in the list answers 502 `Garmin activity types response is invalid` and writes nothing: "Aceito todas" - criteria ATYP-09; N2
- Q7 Two simultaneous record calls upsert on the unique `key`, last write wins, no lock: "Aceito todas" - criteria ATYP-03, ATYP-05; Out of Scope (locking)
- Q8 After the last slice the agent runs the record and list endpoints against the real Garmin through compose, never reading the key: "Aceito todas" - criteria ATYP-02, ATYP-11; check C1
- Q9 Medium scope, three implicit slices, request specs with WebMock, test names without IDs, each requirement proven by a check: "Aceito todas" - criteria ATYP-01 to ATYP-14; checks C2 to C15

## User Stories

### P1: Record the Garmin activity types ⭐ MVP

**User Story**: As the developer of garmin_training_data, I want one endpoint that copies the Garmin activity types into the database so that later features read them from the app.

**Why P1**: Issue #13's first three acceptance criteria.

**Acceptance Criteria** (each line is one EARS pattern, and starts with its requirement ID):

1. **ATYP-01** The database SHALL hold a table `activity_types` with the columns `key` (string, not null), `parent_key` (string, null), `created_at` and `updated_at`, and a unique index on `key`.
2. **ATYP-02** WHEN `POST /activity_types/sync` is called and Garmin answers the activity types list THEN the system SHALL create one row for each listed `key` not yet stored, with `parent_key` set to the element's `parent` or null, and respond 200 with `{"synced": <number of elements in the list>}`.
3. **ATYP-03** WHEN `POST /activity_types/sync` lists a `key` already stored THEN the system SHALL set that row's `parent_key` to the element's current `parent` or null and SHALL NOT create another row.
4. **ATYP-04** WHEN `POST /activity_types/sync` succeeds THEN the system SHALL leave unchanged every stored row whose `key` is not in the list.
5. **ATYP-05** IF a row is inserted with a `key` already stored THEN the database SHALL refuse it.
6. **ATYP-06** IF `GARMIN_API_KEY` is unset or blank THEN `POST /activity_types/sync` SHALL respond 500 with `{"error": "GARMIN_API_KEY is not set"}`, send no HTTP request and leave the table unchanged.
7. **ATYP-07** IF `GARMIN_API_KEY` contains a carriage return or a line feed THEN `POST /activity_types/sync` SHALL respond 500 with `{"error": "GARMIN_API_KEY is invalid"}`, send no HTTP request and leave the table unchanged.
8. **ATYP-08** IF the token request or the activity types request fails, times out or answers an invalid token or a body that is not a JSON array THEN `POST /activity_types/sync` SHALL respond 502 with `{"error": "<the message bin/rails garmin:check_connection prints for that failure>"}` and leave the table unchanged.
9. **ATYP-09** IF an element of the list is not an object with a non-empty string `key`, has a `parent` that is present and not a string, or repeats a `key` of another element THEN `POST /activity_types/sync` SHALL respond 502 with `{"error": "Garmin activity types response is invalid"}` and leave the table unchanged.
10. **ATYP-10** The system SHALL NOT include the value of `GARMIN_API_KEY` or of the bearer token in any response body or Rails log line of `POST /activity_types/sync`, in success and in every failure of ATYP-06 to ATYP-09.

**Independent Test**: With the Garmin endpoints stubbed to return three types, `POST /activity_types/sync` answers `{"synced": 3}` and the table holds three rows; a second call with one `parent` changed answers `{"synced": 3}` and the table still holds three rows, the changed one with the new `parent_key`.

---

### P1: List the recorded activity types ⭐ MVP

**User Story**: As the developer, I want an endpoint that returns the activity types stored in the database so that I can see what was recorded without calling Garmin.

**Why P1**: Issue #13's fourth acceptance criterion.

**Acceptance Criteria**:

1. **ATYP-11** WHEN `GET /activity_types` is called THEN the system SHALL respond 200 with a JSON array holding one object `{"key": <key>, "parent_key": <parent_key or null>}` per stored row, ordered by `key` ascending.
2. **ATYP-12** WHEN `GET /activity_types` is called and the table is empty THEN the system SHALL respond 200 with `[]`.
3. **ATYP-13** WHEN `GET /activity_types` is called THEN the system SHALL send no HTTP request.

**Independent Test**: With two rows stored, `GET /activity_types` answers both in key order; with none, it answers `[]`.

---

### P1: Keep the suite off the network

**Acceptance Criteria**:

1. **ATYP-14** WHILE the RSpec suite runs the system SHALL refuse any real HTTP connection to an external host.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/13 - scope, the two endpoints, create-or-update without duplicates, the four acceptance criteria
- https://developer.garmin.com/gc-developer-program/personal/swagger-docs/ - the activity types endpoint
- Sandbox call of 2026-12-26 through `Garmin::Client` - the shape of the list
- `.specs/features/garmin-connection/spec.md`, `.specs/features/garmin-authentication/spec.md` - error messages, token handling, test naming convention

## Checks

Each check is one command run alone at the repository root, judged by its exit code, with Docker running.

**C1** - The record endpoint stores the real Garmin list and the list endpoint returns it all (ATYP-02, ATYP-11)
Proof: `docker compose run --rm web bash -c 'bin/rails db:prepare && bin/rails runner "app = Rack::MockRequest.new(Rails.application); synced = JSON.parse(app.post(%(/activity_types/sync), %(HTTP_HOST) => %(localhost)).body)[%(synced)]; listed = JSON.parse(app.get(%(/activity_types), %(HTTP_HOST) => %(localhost)).body); exit(synced.to_i.positive? && listed.size == synced ? 0 : 1)"'`

**C2** - The table has the columns and the unique index on `key` (ATYP-01)
Proof: run rspec | has an activity_types table with key, parent_key, timestamps and a unique index on key

**C3** - The record call creates the new types and reports how many Garmin returned (ATYP-02)
Proof: run rspec | creates a row for each new activity type and answers the number of types returned

**C4** - A repeated record call updates the parent and creates no duplicate (ATYP-03)
Proof: run rspec | updates the parent of a stored type without creating another row

**C5** - A stored type missing from the list is kept unchanged (ATYP-04)
Proof: run rspec | keeps unchanged a stored type that Garmin no longer returns

**C6** - The database refuses a repeated key (ATYP-05)
Proof: run rspec | refuses a second row with the same key

**C7** - A missing API key answers 500 with no request (ATYP-06)
Proof: run rspec | answers 500 for a missing API key without any request

**C8** - An API key with a line break answers 500 with no request (ATYP-07)
Proof: run rspec | answers 500 for an API key with a line break without any request

**C9** - A Garmin failure answers 502 with its message and changes nothing (ATYP-08)
Proof: run rspec | answers 502 with the Garmin failure message and leaves the table unchanged

**C10** - An invalid list answers 502 and writes nothing (ATYP-09)
Proof: run rspec | answers 502 for an invalid activity types list and writes nothing

**C11** - The key and the token stay out of the responses and the Rails log (ATYP-10)
Proof: run rspec | keeps the API key and the bearer token out of the response and the Rails log

**C12** - The list endpoint returns the stored types in key order (ATYP-11)
Proof: run rspec | lists the stored activity types ordered by key

**C13** - The list endpoint returns an empty array for an empty table (ATYP-12)
Proof: run rspec | lists an empty array when no activity type is stored

**C14** - The list endpoint sends no HTTP request (ATYP-13)
Proof: run rspec | lists the activity types without any HTTP request

**C15** - The suite refuses real HTTP connections (ATYP-14)
Proof: run rspec | refuses real HTTP connections to external hosts during the suite

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`
