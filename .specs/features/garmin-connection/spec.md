# Garmin Connection Specification

**Approved**: 2026-12-24 - user: "Aprovo a spec"

## Problem Statement

The app has no access to the Garmin Connect training data. Issue #9 asks for the connection to the Garmin Connect Personal API with the key in `GARMIN_API_KEY`, proven by one call to `GET /activity-service/activity/activityTypes/simple`. The Personal API does not accept the key on data calls: the key is first exchanged for a bearer token (a JWT valid 24 hours), and the token goes on each data call.

## Goals

- [ ] One command run in the `web` container authenticates with `GARMIN_API_KEY` and reports how many activity types the Garmin API returned.
- [ ] Every failure of that command names its cause and exits non-zero, with no secret printed.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Reading activities, workouts or any data set other than the activity types list | Issue #9 scopes only the connection and its validation call |
| Storing activity types in the database | Issue #9 asks only that the call returns the list |
| Caching or reusing the bearer token between runs | Q5: a new token on every run |
| Retrying a failed request | One validation call; a failure is reported, not retried |
| An HTTP endpoint of this app exposing the connection | Q1: the validation is a rake task |
| Creating or rotating the Garmin Personal API key | Done by the user at connect.garmin.com |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | The value of `GARMIN_API_KEY` or of the bearer token appears in the command output, in a Rails log or in a tracked file | GARM-08, GARM-11, GARM-12 |
| N2 | The key is sent to any host other than `https://personal.connectapi.garmin.com`, or over plain HTTP | GARM-01 |
| N3 | The test suite makes a real request to Garmin | GARM-10 |

## External behavior

| Behavior relied on | Verified by | Evidence |
| --- | --- | --- |
| The key is exchanged for a token by `POST https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token` with header `Authorization: ApiKey <key>` | doc | https://developer.garmin.com/gc-developer-program/personal/personal-api (curl example), read 2026-12-24 |
| The key cannot be used directly on data calls; there is no refresh token; a token lasts 24 hours or until the key expires | doc | https://developer.garmin.com/gc-developer-program/personal/personal-faq/, read 2026-12-24 |
| The token endpoint answers the JWT as the plain response body | doc | Garmin's official client `garmin/connect-personal-api-python@958ef58`, `src/garmin_personal_api/auth.py` line 130 (`response.text.strip()`) |
| Data calls go to `https://personal.connectapi.garmin.com<path>` with `Authorization: Bearer <token>` and `Accept: application/json` | doc | same client, `constants.py` (`DEFAULT_BASE_URL`) and `client.py` `update_bearer_token` / `_get_response` |
| `GET /activity-service/activity/activityTypes/simple` answers status 200 with a JSON array | sandbox | 2026-12-24: check C2 with the user's key printed `Garmin connection OK: 156 activity types` |
| The API has rate limits, numbers not published; a revoked or expired token answers 401 | doc | personal-faq (rate limits); client README "Bearer-token cache" (401) |

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| How the `web` container reaches `.env` values | Compose interpolation of `${GARMIN_API_KEY}`; no `env_file` | Compose reads the project `.env` for interpolation by default; one variable needs no `env_file` | y - Q6 delegated the compose change |

**Open questions:** none - all resolved or logged above.

## Answers

All nine questions were answered at once with the reply "Aceito todas", which accepts each recommendation as written:

- Q1 Validation run as the rake task `bin/rails garmin:check_connection`: "Aceito todas" - criteria GARM-01, GARM-03; Out of Scope (HTTP endpoint)
- Q2 `Net::HTTP` from the standard library, no new runtime gem: "Aceito todas" - criteria GARM-01, GARM-02, GARM-07
- Q3 `webmock` in the test group, both endpoints stubbed, real connections refused: "Aceito todas" - criteria GARM-10; N3
- Q4 Each RSpec example name starts with its requirement ID: "Aceito todas", then replaced by Q10 - criteria GARM-01 to GARM-08, GARM-10 (proof moved to checks C3 to C11)
- Q5 A new token on every run, no cache: "Aceito todas" - criteria GARM-01; Out of Scope (token reuse)
- Q6 `.env` holds `GARMIN_API_KEY`; `compose.yaml` adds `GARMIN_API_KEY: ${GARMIN_API_KEY}` to `web`: "Aceito todas" - criteria GARM-09; check C1
- Q7 The agent runs the real call through compose after the last slice, never reading the key: "Aceito todas" - criteria GARM-03; check C2
- Q8 Must never N1, N2, N3: "Aceito todas" - criteria GARM-01, GARM-08, GARM-10; N1, N2, N3
- Q10 Requirement IDs in the RSpec example names, after slice S1 was built: "tirar os GARM-número do texto dos testes" - criteria GARM-01 to GARM-08 and GARM-10 lose their proof by ID; each is proven by a check that runs `Run rspec` and finds its example by name, as BACK-05 on backend-app (C3 to C11)
- Q11 Verifier finding: a key or token with CR/LF inside leaks through the Net::HTTP error; recommended `GARMIN_API_KEY is invalid` for the key and `Garmin authentication failed: invalid token` for the token: "Pode corrigir assim" - criteria GARM-11, GARM-12; N1; checks C12, C13
- Q9 Medium scope, two implicit slices, idempotency, concurrency, data lifecycle and state transitions N/A: "Aceito todas" - criteria GARM-01 to GARM-10

## User Stories

### P1: Validate the Garmin connection ⭐ MVP

**User Story**: As the developer of garmin_training_data, I want one command that authenticates with my Personal API key and lists the activity types so that I know the app reaches my Garmin data before building the sync.

**Why P1**: Every later Garmin feature depends on this connection.

**Acceptance Criteria** (each line is one EARS pattern, and starts with its requirement ID):

1. **GARM-01** WHEN the developer runs `bin/rails garmin:check_connection` THEN the system SHALL send `POST https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token` with header `Authorization: ApiKey <GARMIN_API_KEY>`, and SHALL send the key to no other URL.
2. **GARM-02** WHEN the token request answers a 2xx status THEN the system SHALL send `GET https://personal.connectapi.garmin.com/activity-service/activity/activityTypes/simple` with headers `Authorization: Bearer <response body, stripped>` and `Accept: application/json`.
3. **GARM-03** WHEN the activity types request answers status 200 with a JSON array THEN the system SHALL print `Garmin connection OK: <N> activity types`, where N is the array length, and exit with status 0.
4. **GARM-04** IF `GARMIN_API_KEY` is unset or blank THEN the system SHALL print `GARMIN_API_KEY is not set`, exit with status 1 and send no HTTP request.
5. **GARM-05** IF the token request answers a non-2xx status THEN the system SHALL print `Garmin authentication failed: HTTP <status>`, exit with status 1 and send no activity types request.
6. **GARM-06** IF the activity types request answers a status other than 200, or a body that is not a JSON array, THEN the system SHALL print `Garmin activity types request failed: HTTP <status>`, exit with status 1.
7. **GARM-07** IF a request fails to connect or gets no response within 30 seconds THEN the system SHALL print `Garmin request failed: <exception class name>` and exit with status 1.
8. **GARM-08** The system SHALL NOT print, log or store the value of `GARMIN_API_KEY` or of the bearer token, in success and in every failure of GARM-04 to GARM-07.
9. **GARM-09** WHEN `docker compose run web` starts with `GARMIN_API_KEY` defined in the host environment or in `.env` THEN the `web` container SHALL receive `GARMIN_API_KEY` with the same value.
10. **GARM-10** WHILE the RSpec suite runs the system SHALL refuse any real HTTP connection to an external host.
11. **GARM-11** IF `GARMIN_API_KEY` contains a carriage return or a line feed THEN the system SHALL print `GARMIN_API_KEY is invalid`, exit with status 1 and send no HTTP request.
12. **GARM-12** IF the token request answers a 2xx status with a body that, once stripped, contains a carriage return or a line feed THEN the system SHALL print `Garmin authentication failed: invalid token`, exit with status 1 and send no activity types request.

**Independent Test**: With `GARMIN_API_KEY` in `.env`, `docker compose run --rm web bin/rails garmin:check_connection` prints `Garmin connection OK: <N> activity types` and exits 0; with the variable empty it prints `GARMIN_API_KEY is not set` and exits 1.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/9 - scope, the key variable, the validation call and both acceptance criteria
- https://developer.garmin.com/gc-developer-program/personal/personal-api - token endpoint and `ApiKey` header
- https://developer.garmin.com/gc-developer-program/personal/personal-faq/ - no direct key use, no refresh token, 24-hour token, rate limits, personal use only
- https://github.com/garmin/connect-personal-api-python (commit 958ef58) - base URL, bearer header, token as plain body, activity types path

## Checks

Each check is one command run alone at the repository root, judged by its exit code, with Docker running.

**C1** - The `web` container receives `GARMIN_API_KEY` from the host environment (GARM-09)
Proof: `GARMIN_API_KEY=check-value docker compose run --rm --no-deps web printenv GARMIN_API_KEY | grep -qx check-value`

**C2** - The real Garmin API answers the activity types list with the user's key from `.env` (GARM-03)
Proof: `docker compose run --rm web bin/rails garmin:check_connection | grep -qE '^Garmin connection OK: [0-9]+ activity types$'`

**C3** - The API key goes to the token endpoint and to no other URL (GARM-01)
Proof: run rspec | sends the API key to the Garmin token endpoint and to no other URL

**C4** - The activity types request carries the stripped token as bearer and JSON accept (GARM-02)
Proof: run rspec | requests the activity types with the stripped token as bearer and JSON accept

**C5** - The command prints the number of activity types and exits 0 (GARM-03)
Proof: run rspec | prints the number of activity types and exits with status 0

**C6** - The suite refuses real HTTP connections (GARM-10)
Proof: run rspec | refuses real HTTP connections to external hosts during the suite

**C7** - A missing or blank API key is reported with no request (GARM-04)
Proof: run rspec | reports a missing API key as "   " and exits with status 1 without any request

**C8** - A rejected token request is reported with its status and no activity types request (GARM-05)
Proof: run rspec | reports a rejected token request and exits with status 1 without requesting activity types

**C9** - A failed activity types request is reported with its status (GARM-06)
Proof: run rspec | reports a failed activity types request with its status and exits with status 1

**C10** - A request with no response in time is reported with the exception class (GARM-07)
Proof: run rspec | reports a request that gets no response in time with the Faraday exception class and exits with status 1

**C11** - The API key and the bearer token stay out of the output and the Rails log (GARM-08)
Proof: run rspec | keeps the API key and the bearer token out of the output, the Rails log and the cache keys on rejected token

**C12** - A key with a line break is refused with no request (GARM-11)
Proof: run rspec | reports an API key with a line break as invalid and exits with status 1 without any request

**C13** - A token with a line break is refused with no activity types request (GARM-12)
Proof: run rspec | reports a token with a line break as invalid and exits with status 1 without requesting activity types

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`

## Handoff

**Dispatched:** 2026-12-24 - Verifier at `48825cc` (diff `81bc301..48825cc`) - returned FAIL, 1 finding
