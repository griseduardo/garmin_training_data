# Startup Sync Specification

**Approved**: 2026-12-27 - user: "Aprovo a spec"

## Problem Statement

The app records activity types and activities only when their endpoints are called, and an activity holds its type as copied Garmin values with no link to the `activity_types` row. Issue #19 links each activity to its activity type when it is recorded, and records every activity type and every activity, with no type or period filter, when the app's container is first brought up.

## Goals

- [ ] Every row of `activities` points to the `activity_types` row of its type.
- [ ] After the first start of the `web` container, the database holds every Garmin activity type and every Garmin activity.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Deleting activities or types that Garmin no longer returns | Q9: kept, as in activities and activity-types |
| A scheduled or recurring sync (job, cron) | Q9: the sync runs at the first start only |
| Changing `POST /activity_types/sync` or `GET /activity_types` | Q9 |
| Recording at `docker compose build` time | Q1: the image build reaches neither the database nor the key; the sync runs after `db:prepare` |
| The production `Dockerfile` entrypoint | Q1 names the compose start (`Dockerfile.dev`) |
| Locking a startup sync against a concurrent endpoint call | The unique indexes prevent duplicates, as in activities |
| Retrying a failed Garmin request | A failure is reported, not retried, as in garmin-connection |
| Filling `activity_type_id` of activities stored before the migration | Q12: the development database is cleared before S1; the migration runs on an empty `activities` table |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | Two rows hold the same `activity_id` | SYNC-09 |
| N2 | An activity is stored without its activity type | SYNC-05, SYNC-06 |
| N3 | A failed recording leaves a table partly written | SYNC-05, SYNC-11, SYNC-12 |
| N4 | The value of `GARMIN_API_KEY` or of the bearer token appears in the task output, a response body or a Rails log | SYNC-16 |
| N5 | The test suite makes a real request to Garmin | SYNC-17 |

## External behavior

| Behavior relied on | Verified by | Evidence |
| --- | --- | --- |
| The activities search with no `activityType` and no `activitySubType`, paged by `limit=100`, returns every activity of the account once | sandbox | 2026-12-27 `bin/rails runner` through compose with the user's key: 344 activities in pages of 100, 100, 100, 44, 344 distinct `activityId` |
| Every `activityType.typeKey` of an activity is a `key` of the activity types list | sandbox | 2026-12-27, same run: type keys `running` 256, `walking` 51, `strength_training` 37, none missing from the 156 types |
| Search parameters, 400 for a bad filter, `[]` past the end, element shapes | sandbox + doc | `.specs/features/activities/spec.md` External behavior |
| Token exchange, bearer header, 401 handling, 30-second timeouts | test | `spec/requests/activities_sync_spec.rb`, through `Garmin::Client` |

## Assumptions & Open Questions

None - every decision is answered under `## Answers`.

**Open questions:** none - all resolved or logged above.

## Answers

- Q1 When the sync runs: "pode ser depois do prepare mas a ideia é só acontcer na primeira subida do docker (quando monta ele)" - criteria SYNC-13, SYNC-14; Out of Scope (build time)
- Q2 A failure at startup prints its message and the server starts anyway: "seguir como sugerido" - criteria SYNC-10, SYNC-11, SYNC-12, SYNC-15
- Q3 Column `activity_type_id`, not null, foreign key, found by `typeKey` = `key`, old columns kept: "seguir assim" - criteria SYNC-01, SYNC-04, SYNC-06; its migration backfill is replaced by Q12
- Q4 An activity whose type is not stored answers 422 `Activity type <key> is not recorded` and writes nothing: "seguir assim" - criteria SYNC-05
- Q5 Types first, then activities, each atomic; types stay when activities fail: "seguri assim" - criteria SYNC-08, SYNC-09, SYNC-12
- Q6 The task prints `Activity types synced: N` and `Activities: found N, created N, updated N`, never the key or token: "seguir assim" - criteria SYNC-08, SYNC-09, SYNC-16
- Q7 `POST /activities/sync` still requires `activityType`; only the startup sync searches unfiltered: "seguir assim" - criteria SYNC-07, SYNC-09
- Q8 What must never happen, the five items of `## Must never`: "Q8,Q9 e Q10 seguir assim" - criteria SYNC-05, SYNC-06, SYNC-09, SYNC-11, SYNC-12, SYNC-16, SYNC-17
- Q9 Out of scope: deleting missing activities, a scheduled job, the activity types endpoints: "Q8,Q9 e Q10 seguir assim" - Out of Scope
- Q11 The first start is the one that finds `activity_types` empty right after `db:prepare` (a new database volume), not a new container: "seguir o que você recomenda" - criteria SYNC-13, SYNC-14
- Q12 The stored data before S1, said when S1 started: "começar s1, mas pode limpar o banco antes, estamos em fase de implementação aidna" - Out of Scope (filling existing rows); SYNC-02 and SYNC-03 removed
- Q10 Medium scope, three slices (link, `garmin:sync` task, compose start), WebMock tests without requirement IDs in their names, each requirement proven by a check, a final check against the real Garmin: "Q8,Q9 e Q10 seguir assim" - criteria SYNC-01 and SYNC-04 to SYNC-17; checks C1, C2 and C5 to C18

## User Stories

### P1: Link each activity to its activity type ⭐ MVP

**User Story**: As the developer of garmin_training_data, I want every stored activity to point to its activity type so that later features join activities and types in the database.

**Why P1**: Issue #19's first acceptance criterion.

**Acceptance Criteria**:

1. **SYNC-01** The table `activities` SHALL hold a column `activity_type_id` (bigint, not null) indexed and with a foreign key to `activity_types`.
2. **SYNC-04** WHEN `POST /activities/sync` creates or updates an activity THEN the system SHALL set its `activity_type_id` to the id of the `activity_types` row whose `key` equals the element's `activityType.typeKey`.
3. **SYNC-05** IF an element of any page has an `activityType.typeKey` that no `activity_types` row holds THEN `POST /activities/sync` SHALL respond 422 with `{"error": "Activity type <typeKey> is not recorded"}` and leave the `activities` table unchanged.
4. **SYNC-06** IF a row of `activities` is written with a null `activity_type_id` or one that no `activity_types` row holds THEN the database SHALL refuse it.
5. **SYNC-07** IF `activityType` is missing or blank THEN `POST /activities/sync` SHALL still respond 400 with `{"error": "activityType is required"}` and send no HTTP request.

**Independent Test**: With the type `running` stored and Garmin stubbed to return one running activity, `POST /activities/sync?activityType=running` stores the activity with `activity_type_id` equal to the `running` row's id; with `running` not stored, the call answers 422 and stores nothing.

---

### P1: Record every type and activity with one task ⭐ MVP

**User Story**: As the developer, I want one command that records all Garmin activity types and then all Garmin activities so that the database holds the whole account.

**Why P1**: Issue #19's second and third acceptance criteria.

**Acceptance Criteria**:

1. **SYNC-08** WHEN `bin/rails garmin:sync` runs THEN it SHALL record the Garmin activity types as `POST /activity_types/sync` does and print `Activity types synced: <number of types returned>`.
2. **SYNC-09** WHEN `bin/rails garmin:sync` has recorded the activity types THEN it SHALL request the Garmin activities search with no `activityType` and no `activitySubType`, `start=0` and `limit=100`, the next page with `start` increased by 100 while the last page held 100 activities, record the activities as `POST /activities/sync` does (one row per `activityId`, SYNC-04 included), print `Activities: found <found>, created <created>, updated <updated>` and exit 0.
3. **SYNC-10** IF `GARMIN_API_KEY` is unset, blank or contains a carriage return or a line feed THEN `bin/rails garmin:sync` SHALL print `GARMIN_API_KEY is not set` or `GARMIN_API_KEY is invalid` respectively, send no HTTP request, write nothing and exit 1.
4. **SYNC-11** IF the activity types request fails, times out, answers an invalid token, a body that is not a JSON array or an invalid list THEN `bin/rails garmin:sync` SHALL print the message `POST /activity_types/sync` answers for that failure, write nothing, send no activities request and exit 1.
5. **SYNC-12** IF the activity types are recorded and the activities recording then fails with any failure `POST /activities/sync` answers 422 or 502 for THEN `bin/rails garmin:sync` SHALL print the message that endpoint answers, keep the recorded activity types, leave the `activities` table unchanged and exit 1.

**Independent Test**: With Garmin stubbed to return two types and 100 then 3 activities, `bin/rails garmin:sync` prints `Activity types synced: 2` and `Activities: found 103, created 103, updated 0`, and both tables hold the rows.

---

### P1: Run the sync on the first start of the app ⭐ MVP

**User Story**: As the developer, I want the first `docker compose up` to fill the database from Garmin so that a new environment starts with the data.

**Why P1**: Issue #19's "no build da app".

**Acceptance Criteria**:

1. **SYNC-13** WHEN the `web` service starts with its default command and `activity_types` is empty after `db:prepare` THEN the system SHALL run `bin/rails garmin:sync` before starting the server.
2. **SYNC-14** WHEN the `web` service starts with its default command and `activity_types` holds at least one row after `db:prepare` THEN the system SHALL start the server without calling Garmin.
3. **SYNC-15** WHEN the startup sync exits with any status THEN the system SHALL start the server.

**Independent Test**: Against an empty database, starting the service prints the two sync lines and then the server answers `GET /up`; starting it again prints no sync line.

---

### P1: Keep secrets and the network out

**Acceptance Criteria**:

1. **SYNC-16** The system SHALL NOT include the value of `GARMIN_API_KEY` or of the bearer token in the output of `bin/rails garmin:sync`, in a response body of `POST /activities/sync` or in a Rails log line, in success and in every failure of SYNC-05 and SYNC-10 to SYNC-12.
2. **SYNC-17** WHILE the RSpec suite runs the system SHALL refuse any real HTTP connection to an external host.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/19 - link activity to type, record every type and activity at the app's start, the three acceptance criteria
- Issue #18, named as reference by #19, is deleted on GitHub (410) and was not read
- Sandbox call of 2026-12-27 through `Garmin::Client` - unfiltered paging and the type keys
- `.specs/features/activities/spec.md`, `.specs/features/activity-types/spec.md` - recording rules, error messages, test approach

## Checks

Run alone at the repository root, judged by its exit code, with Docker running.

**C1** - The task records the real Garmin types and every real activity, each linked to its type (SYNC-08, SYNC-09)
Proof: `docker compose run --rm web bash -c 'bin/rails db:prepare && bin/rails garmin:sync && bin/rails runner "exit(Activity.count.positive? && Activity.joins(%(JOIN activity_types ON activity_types.id = activities.activity_type_id)).where(%(activity_types.key = activities.type_key)).count == Activity.count ? 0 : 1)"'`

**C2** - The column links each activity to activity_types (SYNC-01)
Proof: run rspec | has an activity_type_id column with a foreign key to activity_types

**C5** - Created and updated activities point to their type (SYNC-04)
Proof: run rspec | links each created and updated activity to the activity type of its type key

**C6** - An activity of an unrecorded type answers 422 and writes nothing (SYNC-05)
Proof: run rspec | answers 422 for an activity whose type is not recorded and writes nothing

**C7** - The database refuses an activity without a recorded type (SYNC-06)
Proof: run rspec | refuses an activity without a recorded activity type

**C8** - A missing activityType still answers 400 with no request (SYNC-07)
Proof: run rspec | answers 400 for a missing activityType without any request

**C9** - The task records the activity types and prints the count (SYNC-08)
Proof: run rspec | records the activity types and prints how many were synced

**C10** - The task records every activity without filters and prints the counts (SYNC-09)
Proof: run rspec | records every activity without filters and prints the counts

**C11** - A missing or broken API key prints its problem with no request (SYNC-10)
Proof: run rspec | prints the API key problem without any request and exits 1

**C12** - An activity types failure prints its message and writes nothing (SYNC-11)
Proof: run rspec | prints the activity types failure, writes nothing and exits 1

**C13** - An activities failure keeps the recorded types (SYNC-12)
Proof: run rspec | keeps the activity types when the activities fail and exits 1

**C14** - The first start runs the sync on an empty database (SYNC-13)
Proof: run rspec | runs the Garmin sync when no activity type is stored

**C15** - A later start skips the sync (SYNC-14)
Proof: run rspec | skips the Garmin sync when activity types are stored

**C16** - The server starts whatever the sync exit status (SYNC-15)
Proof: run rspec | starts the server whatever the sync exit status

**C17** - The key and the token stay out of the output and the log (SYNC-16)
Proof: run rspec | keeps the API key and the bearer token out of the sync output and the Rails log

**C18** - The suite refuses real HTTP connections (SYNC-17)
Proof: run rspec | refuses real HTTP connections to external hosts while syncing

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`
