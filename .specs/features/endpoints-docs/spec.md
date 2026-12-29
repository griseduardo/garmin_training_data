# Endpoints Docs Specification

**Approved**: 2026-12-29 - user: "Aprovo com os padrões"

## Problem Statement

The app serves five HTTP endpoints and none is documented: whoever calls them reads the controllers to learn the parameters, the response fields and the errors. Nothing tells a session that changes or adds an endpoint to keep a documentation in step.

## Goals

- [ ] Every endpoint in `config/routes.rb` is documented in `docs/api.md`, with its parameters, its success response and each error it answers.
- [ ] CLAUDE.md tells every session to check `docs/api.md` whenever an endpoint is created or changed.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Creating or changing an endpoint | Issue #31 leaves it out of scope |
| OpenAPI, rswag or a Swagger UI | Q1 chose a hand-written Markdown file |
| A test that fails when the docs drift from the code | It would change `spec/`, which N1 forbids; checks C9 and C10 compare the docs with the routes and the controllers at the end of this feature |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | An endpoint is created or changed: a file under `app/`, `config/`, `db/`, `lib/` or `spec/` changes | DOCS-11 |
| N2 | An example in the docs holds a real key, token or `.env` value | DOCS-12 |
| N3 | The docs describe a route, parameter, field or message the app does not have, or leave out one it has | DOCS-01, DOCS-13 |

## External behavior

None - the feature writes Markdown and touches no code; no request the app sends to Garmin changes.

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Where the docs live and in which language | `docs/api.md`, in English (DOCS-01) | A file of its own keeps the README short; README, CLAUDE.md and code are in English | y - Q4 |
| README points to the docs | A `## Endpoints` section in README.md with one line linking `docs/api.md` (DOCS-09) | A newcomer opens the README first | y - Q4 |
| Size | No design.md, no tasks.md; one slice closing DOCS-01 to DOCS-13 | One Markdown file and two edits, no architectural choice | y - Q4 |

**Open questions:** none - all resolved or logged above.

## Answers

- Q1 How to document the endpoints - Markdown, hand-written OpenAPI, rswag or a README section: "Markdown (Recomendado)" - criteria DOCS-01; Out of Scope
- Q2 What each endpoint's documentation covers: "Completo (Recomendado)" - criteria DOCS-02 to DOCS-08
- Q3 What must never happen: "Endpoint alterado (Recomendado),Chave no exemplo (Recomendado),Doc divergente (Recomendado)" - N1 to N3; criteria DOCS-11, DOCS-12, DOCS-13
- Q4 `docs/api.md` in English, README `## Endpoints` link, one slice without tasks.md: "Aprovo com os padrões" - criteria DOCS-01, DOCS-09; Assumptions
- Q5 The global gitignore holds `docs/`, so git ignores `docs/api.md` - an exception in the repo `.gitignore`, `git add -f`, or `API.md` at the root: "Exceção no .gitignore (Recomendado)" - criteria DOCS-14

## User Stories

### P1: Every endpoint documented ⭐ MVP

**User Story**: As a developer calling the API, I want one document with every endpoint so that I learn its parameters, responses and errors without reading the controllers.

**Why P1**: The first two acceptance criteria of issue #31.

**Acceptance Criteria** (each line is one EARS pattern, and starts with its requirement ID):

1. **DOCS-01** The repository SHALL hold `docs/api.md`, in English, with one section headed `## <METHOD> <path>` for each of the five routes of `config/routes.rb` - `GET /up`, `GET /activity_types`, `POST /activity_types/sync`, `GET /activities`, `POST /activities/sync` - and no section for a route the app does not have.
2. **DOCS-02** The `GET /up` section SHALL state that it answers `200` when the app boots without exceptions and `500` otherwise, and that it takes no parameter.
3. **DOCS-03** The `GET /activity_types` section SHALL document the optional `with_activities` parameter (`true` or `false`, default `false`); that `true` lists only the types that have activities while at least one activity is stored, and every type otherwise; that the list is ordered by `key`; the fields `key` (string) and `parent_key` (string or `null`) with a JSON example; and the `400` answer `{"error": "with_activities must be true or false"}` for any other value.
4. **DOCS-04** The `POST /activity_types/sync` section SHALL document that it takes no parameter, imports the activity types of the Garmin account by `key`, updates `parent_key` of a stored type, keeps a stored type Garmin no longer returns, and answers `200` with `{"synced": <number of types Garmin returned>}`; the `500` answers `GARMIN_API_KEY is not set` and `GARMIN_API_KEY is invalid`; and the `502` answer `Garmin activity types response is invalid`.
5. **DOCS-05** The `GET /activities` section SHALL document the optional `activity_type_id` parameter (digits only) that keeps the activities of that stored activity type id; the order by `start_time_local` newest first, ties by `activity_id` newest first; the 18 fields `activity_id`, `activity_name`, `description`, `start_time_local`, `distance`, `duration`, `elevation_gain`, `elevation_loss`, `average_speed`, `max_speed`, `calories`, `average_hr`, `max_hr`, `is_pr`, `type_id`, `type_key`, `parent_type_id`, `activity_type_id`, each with its JSON type, `start_time_local` as `YYYY-MM-DD HH:MM:SS`; a JSON example; and the `400` answer `{"error": "activity_type_id must be an integer"}`.
6. **DOCS-06** The `POST /activities/sync` section SHALL document the required `activityType` and the optional `activitySubType` parameters, passed to Garmin as filters; that it imports every page of matching activities by `activity_id` and links each to the stored activity type of its type key; and the `200` answer `{"found": n, "created": n, "updated": n}` with what each count means.
7. **DOCS-07** The `POST /activities/sync` section SHALL document each error it answers: `400` `activityType is required`; `500` `GARMIN_API_KEY is not set` and `GARMIN_API_KEY is invalid`; `422` `Garmin rejected the activity type or subtype` and `Activity type <key> is not recorded`; `502` `Garmin activities response is invalid`; and that no activity is written when any of them is answered.
8. **DOCS-08** The `docs/api.md` SHALL document once, and both sync sections SHALL link to, the `502` answers of a Garmin failure: `Garmin <resource> request failed: HTTP <status>`, `Garmin authentication failed: invalid token`, `Garmin authentication failed: HTTP <status>` and `Garmin request failed: <Faraday error class>`, with what causes each.
9. **DOCS-09** The README.md SHALL hold a `## Endpoints` section that links to `docs/api.md`.

**Independent Test**: Open `docs/api.md` on GitHub: five sections, and every message a controller renders appears in it.

---

### P1: Docs kept in step with the endpoints ⭐ MVP

**User Story**: As the developer working with Claude, I want CLAUDE.md to require a look at `docs/api.md` on every endpoint change so that the docs stay true.

**Why P1**: The third acceptance criterion of issue #31.

**Acceptance Criteria**:

10. **DOCS-10** The CLAUDE.md SHALL name `docs/api.md` in `## Layout`, and SHALL state under `## Conventions` that whenever an endpoint is created or changed - its route, parameters, response fields or error messages - `docs/api.md` is checked and updated in the same commit.
11. **DOCS-11** The commits of this feature SHALL change no file under `app/`, `config/`, `db/`, `lib/` or `spec/`.
12. **DOCS-12** The `docs/api.md` SHALL show the Garmin key only as the placeholder `<your-key>` and hold no key, token or `.env` value, and the commits of this feature SHALL track no file named `.env` or `.env.*`.
13. **DOCS-13** The `docs/api.md` SHALL hold, character for character, every error message a controller under `app/controllers` renders as a string literal.

14. **DOCS-14** The repository `.gitignore` SHALL keep `docs/api.md` tracked and every other file under `docs/` ignored, whatever a global gitignore says about `docs/`.

**Independent Test**: `git diff adef3ac HEAD --stat` lists only `docs/api.md`, README.md, CLAUDE.md, `.gitignore` and `.specs/`.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/31 - the scope and the three acceptance criteria
- `config/routes.rb`, `app/controllers/*.rb`, `app/services/garmin/failure_message.rb`, `app/services/garmin/activities_sync.rb`, `app/services/garmin/activity_types_sync.rb` at `adef3ac` - the routes, parameters, fields and messages DOCS-02 to DOCS-08 document

## Checks

Each check is one command run alone at the repository root, judged by its exit code.

**C1** - Five sections, one per route (DOCS-01)
Proof: `test "$(grep -cE '^## (GET|POST) /' docs/api.md)" -eq 5 && for r in 'GET /up' 'GET /activity_types' 'POST /activity_types/sync' 'GET /activities' 'POST /activities/sync'; do grep -qx "## $r" docs/api.md || exit 1; done`

**C2** - Health check documented (DOCS-02)
Proof: `sed -n '/^## GET \/up$/,/^## /p' docs/api.md | grep -qF '500'`

**C3** - Activity types listing documented (DOCS-03)
Proof: `s="$(sed -n '/^## GET \/activity_types$/,/^## [A-Z]/p' docs/api.md)"; for t in with_activities parent_key 'with_activities must be true or false' 400; do grep -qF "$t" <<<"$s" || exit 1; done`

**C4** - Activity types sync documented (DOCS-04)
Proof: `s="$(sed -n '/^## POST \/activity_types\/sync$/,/^## [A-Z]/p' docs/api.md)"; for t in synced 'GARMIN_API_KEY is not set' 'GARMIN_API_KEY is invalid' 'Garmin activity types response is invalid'; do grep -qF "$t" <<<"$s" || exit 1; done`

**C5** - Activities listing documented with its 18 fields (DOCS-05)
Proof: `s="$(sed -n '/^## GET \/activities$/,/^## [A-Z]/p' docs/api.md)"; for t in activity_type_id activity_name description start_time_local distance duration elevation_gain elevation_loss average_speed max_speed calories average_hr max_hr is_pr type_id type_key parent_type_id 'YYYY-MM-DD HH:MM:SS' 'activity_type_id must be an integer'; do grep -qF "$t" <<<"$s" || exit 1; done`

**C6** - Activities sync documented (DOCS-06, DOCS-07)
Proof: `s="$(sed -n '/^## POST \/activities\/sync$/,/^## [A-Z]/p' docs/api.md)"; for t in activityType activitySubType found created updated 'activityType is required' 'Garmin rejected the activity type or subtype' 'is not recorded' 'Garmin activities response is invalid' 422; do grep -qF "$t" <<<"$s" || exit 1; done`

**C7** - Garmin failures documented once (DOCS-08)
Proof: `for t in 'request failed: HTTP <status>' 'Garmin authentication failed: invalid token' 'Garmin authentication failed: HTTP <status>' 'Garmin request failed: <'; do grep -qF "$t" docs/api.md || exit 1; done`

**C8** - README links the docs (DOCS-09)
Proof: `sed -n '/^## Endpoints/,/^## [^E]/p' README.md | grep -qF 'docs/api.md'`

**C9** - CLAUDE.md names the docs and the rule (DOCS-10)
Proof: `sed -n '/^## Layout/,/^## [^L]/p' CLAUDE.md | grep -qF 'docs/api.md' && sed -n '/^## Conventions/,/^## [^C]/p' CLAUDE.md | grep -qF 'docs/api.md'`

**C10** - No code changed (DOCS-11)
Proof: `git diff --quiet adef3ac HEAD -- app config db lib spec`

**C11** - No key in the docs and no `.env` tracked (DOCS-12)
Proof: `! git ls-files | grep -qE '(^|/)\.env' && ! grep -qE '(ApiKey|Bearer) [A-Za-z0-9_.-]{20,}|GARMIN_API_KEY=[^<]' docs/api.md`

**C12** - Every controller message in the docs (DOCS-13)
Proof: `grep -ohE 'error: "[^"#]+"' app/controllers/*.rb | sed -E 's/^error: "(.*)"$/\1/' | while IFS= read -r m; do grep -qF "$m" docs/api.md || exit 1; done`

**C13** - `docs/api.md` tracked, the rest of `docs/` ignored (DOCS-14)
Proof: `test -n "$(git ls-files docs/api.md)" && ! git check-ignore -q docs/api.md && git check-ignore -q docs/plans/any-plan.md`

---

**Build**: `docker compose build`
