# Activity Types Listing Specification

**Approved**: 2026-12-28 - user: "Aprovo a spec"

## Problem Statement

`GET /activity_types` returns every stored activity type and accepts no filter. Issue #21 fixes that behavior when no filter is passed and adds a `with_activities` filter that returns only the types that already have activities recorded, falling back to every type while no activity is recorded.

## Goals

- [ ] Without a filter, `GET /activity_types` returns every stored activity type.
- [ ] With `with_activities`, it returns only the types that have activities, or every type when no activity is stored.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Filters by `key` and `parent_key` | Q1: not needed for now |
| Changing `POST /activity_types/sync` or the stored data | Issue #21 changes only the listing |
| Authentication on the endpoint | As in activity-types: the app runs locally for one user |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | With `with_activities=true` and activities stored, the listing returns a type that has no activity | ATL-02 |
| N2 | The listing without filter stops returning every stored type | ATL-01 |
| N3 | The listing sends an HTTP request to Garmin | ATL-06 |

## External behavior

None - the listing reads only the app database and calls no third party.

## Assumptions & Open Questions

None - every decision was asked and answered; see `## Answers`.

**Open questions:** none - all resolved or logged above.

## Answers

- Q1 Create the `key` and `parent_key` filters: "EU me confundi, pensando bem vamos deixar sem os filtros de key e parent_key, pois não vai ser necessário a princípio" - Out of Scope (filters by `key` and `parent_key`); Q2 and Q5's combination with `key`/`parent_key` dropped
- Q3 `true` filters, `false` or absent does not, any other value answers 400 `with_activities must be true or false`: "Aceito todas" - criteria ATL-01, ATL-02, ATL-04, ATL-05
- Q4 A type has activities only when an activity references it through `activity_type_id`, its parent is not listed for it: "Aceito todas" - criteria ATL-02
- Q5 With `with_activities=true` and no activity stored, every type is returned: "Aceito todas" - criteria ATL-03
- Q6 Response unchanged, `[{"key", "parent_key"}]` ordered by `key`, each type once: "Aceito todas" - criteria ATL-01, ATL-02, ATL-03
- Q7 What must never happen, N1 to N3: "Aceito todas" - criteria ATL-01, ATL-02, ATL-06
- Q8 Medium scope, two implicit slices (S1 unfiltered and `with_activities=false`; S2 `with_activities=true`, fallback and invalid value), request specs with WebMock, test names without IDs, each requirement proven by a check: "Aceito todas" - criteria ATL-01 to ATL-06; checks C1 to C6

## User Stories

### P1: List every activity type without filter ⭐ MVP

**User Story**: As the developer of garmin_training_data, I want the listing without filter to return every stored activity type so that I see everything recorded.

**Why P1**: Issue #21, first acceptance criterion.

**Acceptance Criteria**:

1. **ATL-01** WHEN `GET /activity_types` is called without `with_activities` THEN the system SHALL respond 200 with a JSON array holding one object `{"key": <key>, "parent_key": <parent_key or null>}` per stored activity type, ordered by `key` ascending.
2. **ATL-04** WHEN `GET /activity_types?with_activities=false` is called THEN the system SHALL respond 200 with the same array as ATL-01.
3. **ATL-06** WHEN `GET /activity_types` is called with or without `with_activities` THEN the system SHALL send no HTTP request.

**Independent Test**: With three types stored and activities on one of them, `GET /activity_types` answers the three types in key order.

---

### P1: List only the activity types with activities ⭐ MVP

**User Story**: As the developer, I want to list only the activity types that have activities so that I see the types I actually practise.

**Why P1**: Issue #21, second and third acceptance criteria.

**Acceptance Criteria**:

1. **ATL-02** WHILE at least one activity is stored, WHEN `GET /activity_types?with_activities=true` is called THEN the system SHALL respond 200 with one object `{"key", "parent_key"}` per stored activity type that at least one activity references through `activity_type_id`, each type once, ordered by `key` ascending.
2. **ATL-03** WHILE no activity is stored, WHEN `GET /activity_types?with_activities=true` is called THEN the system SHALL respond 200 with the same array as ATL-01.
3. **ATL-05** IF `with_activities` has a value other than `true` or `false` THEN `GET /activity_types` SHALL respond 400 with `{"error": "with_activities must be true or false"}`.

**Independent Test**: With types `running`, `cycling` and `trail_running` stored and two activities of `running`, `GET /activity_types?with_activities=true` answers only `running`; with no activity stored, it answers the three types.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/21 - the unfiltered listing, `with_activities` and its fallback
- `app/controllers/activity_types_controller.rb` - the current listing, with no filter
- `.specs/features/activity-types/spec.md` - ATYP-11 to ATYP-13, the response shape and the test convention

## Checks

Each check is one command run alone at the repository root, judged by its exit code, with Docker running.

**C1** - The listing without filter returns every stored type in key order (ATL-01)
Proof: run rspec | lists the stored activity types ordered by key

**C2** - `with_activities=true` returns only the types with activities (ATL-02)
Proof: run rspec | lists only the activity types that have activities

**C3** - `with_activities=true` returns every type when no activity is stored (ATL-03)
Proof: run rspec | lists every activity type when no activity is stored

**C4** - `with_activities=false` returns every type (ATL-04)
Proof: run rspec | lists every activity type when with_activities is false

**C5** - An invalid `with_activities` answers 400 (ATL-05)
Proof: run rspec | answers 400 for an invalid with_activities value

**C6** - The listing sends no HTTP request (ATL-06)
Proof: run rspec | lists the activity types without any HTTP request

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`
