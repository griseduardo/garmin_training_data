# Garmin Authentication Specification

**Approved**: 2026-12-24 - user: "Aprovo a spec" (after Q10)

## Problem Statement

`Garmin::Client` asks the Garmin Personal API for a new bearer token on every call and talks to it through `Net::HTTP` directly. Issue #11 asks for an authentication layer that obtains the token, keeps it in a cache, reuses it while it is valid and obtains a new one when it stops being valid, with Faraday in place of net/http. The token is a JWT valid 24 hours, with no refresh token: a new one comes from the same token endpoint.

This feature changes two decisions of garmin-connection: its Q5 (a new token on every run) and the exception class names GARM-07 prints, which become Faraday's. Every other GARM criterion keeps holding and its tests stay green.

## Goals

- [ ] Two Garmin calls in the same app process within the token's lifetime send one token request between them.
- [ ] A token that expired, or that Garmin rejects with 401, is replaced without the developer doing anything.
- [ ] No code under `app/` or `lib/` uses `Net::HTTP` directly.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Reading activities, workouts or any data set other than the activity types list | Issue #11 scopes authentication only |
| Locking so that only one process refreshes the token at a time | Q1: both processes request a token, the last write wins |
| Retrying on 429, 5xx or network failures | Issue #11 asks for token renewal, not for request retries |
| Encrypting the cached token | The issue asks the token to live in the cache; the cache store is not tracked by git |
| Creating or rotating the Garmin Personal API key | Done by the user at connect.garmin.com |
| Keeping the token between two processes in development (two rake runs, a server restart) | Q10: Garmin calls will run from an app endpoint; development keeps `:memory_store` |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | The value of `GARMIN_API_KEY` or of the bearer token appears in the command output, in a Rails log, in a cache key or in a tracked file | AUTH-12 |
| N2 | The key is sent to any host other than `https://personal.connectapi.garmin.com`, or over plain HTTP | AUTH-02 |
| N3 | A token obtained with one API key is used with another key | AUTH-02, AUTH-03 |
| N4 | A token is reused when its `exp` is one hour away or less | AUTH-04 |
| N5 | The test suite makes a real request to Garmin | AUTH-13 |

## External behavior

| Behavior relied on | Verified by | Evidence |
| --- | --- | --- |
| The token endpoint is `POST https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token` with `Authorization: ApiKey <key>`, answering the JWT as the plain body | doc | garmin-connection spec, External behavior rows 1 and 3; Garmin's client `auth.py` (`response.text.strip()`), read 2026-12-24 |
| The response carries no `expires_in`; the expiry is the JWT payload `exp` claim, in seconds since the epoch | doc | `garmin/connect-personal-api-python` `auth.py` `_jwt_expiration()` (base64url-decodes the second segment, `float(payload["exp"])`), read 2026-12-24 |
| A token lasts 24 hours or until the key expires; no refresh token exists; a new token comes from calling the token endpoint again | doc | https://developer.garmin.com/gc-developer-program/personal/personal-faq/, read 2026-12-24 |
| Garmin's own client reuses a cached token only while more than one hour remains before `exp`, and keys its cache by a SHA-256 of base URL and key | doc | `auth.py` `_BEARER_TOKEN_REFRESH_WINDOW_SECONDS = 60 * 60` and `fingerprint = hashlib.sha256(...)`, read 2026-12-24 |
| A revoked or expired token answers 401 on a data call | doc | client README, "Bearer-token cache" section, read 2026-12-24 |
| Whether a new token revokes the ones issued before it, and the token endpoint's rate limit | doc | Not stated by Garmin (FAQ and client read 2026-12-24); the design sends no more token requests than the criteria require |
| The activity types request answers 200 with a JSON array | sandbox | garmin-connection check C2, 2026-12-24: `Garmin connection OK: 156 activity types` |

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Puma processes in development | One process, so one memory cache | `config/puma.rb` starts workers only when `WEB_CONCURRENCY` is set, and `compose.yaml` does not set it | y - settled by the code |

**Open questions:** none - all resolved or logged above.

## Answers

All nine questions were answered at once with the reply "Aceito todas", which accepts each recommendation as written:

- Q1 Two processes without a valid token both request one, last write wins, no lock: "Aceito todas" - Out of Scope (locking)
- Q2 `Rails.cache`; development moves to `:solid_cache_store` on a `cache` database, as production; test uses a `MemoryStore` per example: "Aceito todas", then replaced by Q10 for development - criteria AUTH-02, AUTH-03
- Q3 A token is reused only while its `exp` is more than 3600 seconds away: "Aceito todas" - criteria AUTH-04, AUTH-06; N4
- Q4 A 401 on a call with a cached token drops it, gets a new token and repeats the call once; a 401 with a fresh token fails: "Aceito todas" - criteria AUTH-08, AUTH-09
- Q5 Faraday with its default adapter; no app code references `Net::HTTP`: "Aceito todas" - criteria AUTH-01
- Q6 Network failures keep `Garmin request failed: <exception class name>`, with Faraday's classes: "Aceito todas" - criteria AUTH-10
- Q7 Cache key `garmin/access_token/<SHA-256 hex of the API key>`: "Aceito todas" - criteria AUTH-02, AUTH-03, AUTH-12; N1, N3
- Q8 Test names carry no requirement ID; each requirement is proven by a check that finds its example by name in `Run rspec`: "Aceito todas" - criteria AUTH-01 to AUTH-13 (proof moved to checks C3 to C15)
- Q9 After the last slice the agent runs the command twice through compose with the key from `.env`, never reading it, and checks the cache holds the token: "Aceito todas", then replaced by Q10 - criteria AUTH-03; check C1
- Q10 Where the token is used in practice, after the spec was first approved: "mas na prática não vai ser rake task, vai ser endpoint da app"; the proposal that followed (development keeps `:memory_store` with no cache database, AUTH-14 and C16 removed, C1 and C2 merged into one check in a single process) answered "pode sim" - criteria AUTH-02, AUTH-03; check C1; Out of Scope (token between processes in development)

## User Stories

### P1: Reuse the Garmin token ⭐ MVP

**User Story**: As the developer of garmin_training_data, I want the Garmin token obtained once and reused while it is valid so that each Garmin call does not spend a token request.

**Why P1**: Every later Garmin sync makes several calls; a token per call multiplies requests against an unpublished rate limit.

**Acceptance Criteria** (each line is one EARS pattern, and starts with its requirement ID):

1. **AUTH-01** The system SHALL send every request to the Garmin API through Faraday, and no Ruby file under `app/` or `lib/` SHALL reference `Net::HTTP` or require `net/http`.
2. **AUTH-02** WHEN a Garmin data call needs a token and `Rails.cache` holds no token under `garmin/access_token/<SHA-256 hex of GARMIN_API_KEY>` THEN the system SHALL send `POST https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token` with header `Authorization: ApiKey <GARMIN_API_KEY>`, store the stripped response body under that key, and send the key to no other URL.
3. **AUTH-03** WHILE `Rails.cache` holds a token under the key of the current `GARMIN_API_KEY` the system SHALL send it as `Authorization: Bearer <token>` on the data call and send no token request.
4. **AUTH-04** WHEN a token is stored THEN the system SHALL set its cache entry to expire 3600 seconds before the token's `exp`, so that from that moment the next data call requests a new token.
5. **AUTH-05** IF the token request answers a 2xx status whose stripped body is not three base64url segments separated by dots with a JSON payload holding a numeric `exp` later than now THEN the system SHALL print `Garmin authentication failed: invalid token`, exit with status 1, store nothing in the cache and send no activity types request.
6. **AUTH-06** WHEN a new token's `exp` is 3600 seconds away or less but later than now THEN the system SHALL use it for the data call and SHALL NOT store it in the cache.
7. **AUTH-07** IF the token request answers a non-2xx status THEN the system SHALL print `Garmin authentication failed: HTTP <status>`, exit with status 1 and leave the cache without a token for that key.

**Independent Test**: With `GARMIN_API_KEY` in `.env`, one `bin/rails runner` process runs the connection check twice: both print `Garmin connection OK: <N> activity types`, and the token is in `Rails.cache` afterwards.

---

### P1: Replace a rejected token ⭐ MVP

**User Story**: As the developer, I want a token Garmin rejects before its `exp` replaced automatically so that a revoked token never blocks the calls until it expires.

**Why P1**: Issue #11 asks for a new token whenever the cached one stops being valid, not only when it expires.

**Acceptance Criteria**:

1. **AUTH-08** WHEN a data call made with a token read from the cache answers 401 THEN the system SHALL delete that cache entry, request a new token as AUTH-02 does and repeat the data call once with the new token.
2. **AUTH-09** IF a data call made with a token just obtained from the token endpoint answers 401 THEN the system SHALL print `Garmin activity types request failed: HTTP 401`, exit with status 1, delete that token's cache entry and send no further request.

**Independent Test**: with a cached token that the stubbed data endpoint rejects with 401 and a fresh token it accepts, the command prints `Garmin connection OK: 3 activity types` after exactly two activity types requests and one token request.

---

### P1: Keep failures and secrets as they were

**User Story**: As the developer, I want the move to Faraday to keep every failure named and every secret hidden.

**Why P1**: garmin-connection's guarantees must survive the change of HTTP library.

**Acceptance Criteria**:

1. **AUTH-10** IF a request fails to connect or gets no response within 30 seconds THEN the system SHALL print `Garmin request failed: <exception class name>` and exit with status 1.
2. **AUTH-11** The system SHALL configure each Garmin request with a 30-second open timeout and a 30-second read timeout.
3. **AUTH-12** The system SHALL NOT print or log the value of `GARMIN_API_KEY` or of the bearer token, nor put either in a cache key, in success and in every failure of AUTH-05 to AUTH-10.
4. **AUTH-13** WHILE the RSpec suite runs the system SHALL refuse any real HTTP connection to an external host, including connections made through Faraday.

**Independent Test**: the suite, with every Garmin endpoint stubbed, stays green, and a stubbed timeout prints `Garmin request failed: Faraday::TimeoutError`.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/11 - scope, Faraday in place of net/http, token obtained, cached, reused and renewed, the four acceptance criteria
- `.specs/features/garmin-connection/spec.md` - endpoints, messages and Must never rows this feature keeps
- https://developer.garmin.com/gc-developer-program/personal/personal-faq/ - 24-hour token, no refresh token, unpublished rate limits
- https://github.com/garmin/connect-personal-api-python (`auth.py`, `client.py`, README) - `exp` claim, one-hour refresh window, cache fingerprint, 401 not retried

## Checks

Each check is one command run alone at the repository root, judged by its exit code, with Docker running.

**C1** - The real Garmin API answers two checks in one process, and the token is cached under the key digest (AUTH-02, AUTH-03)
Proof: `docker compose run --rm web bin/rails runner 'check = -> { Garmin::ConnectionCheck.new(api_key: ENV["GARMIN_API_KEY"], output: $stdout).call }; exit(check.call.zero? && check.call.zero? && Rails.cache.exist?("garmin/access_token/#{Digest::SHA256.hexdigest(ENV.fetch("GARMIN_API_KEY"))}"))'`

**C3** - No application code references net/http (AUTH-01)
Proof: run rspec | uses no Net::HTTP in the application code

**C4** - An empty cache leads to one token request with the key, stored under the key digest (AUTH-02)
Proof: run rspec | requests a token with the API key and stores it under the key digest when the cache is empty

**C5** - A cached token is sent as bearer with no token request (AUTH-03)
Proof: run rspec | reuses the cached token as bearer without a token request

**C6** - The cache entry expires one hour before the token's exp (AUTH-04)
Proof: run rspec | expires the cached token one hour before its exp

**C7** - A token body that is not a JWT with a future exp is refused and not cached (AUTH-05)
Proof: run rspec | reports a token that is not a JWT with a future exp as invalid without caching it

**C8** - A token with one hour or less left is used and not cached (AUTH-06)
Proof: run rspec | uses a token with one hour or less left without caching it

**C9** - A rejected token request leaves no token in the cache (AUTH-07)
Proof: run rspec | reports a rejected token request and leaves the cache without a token

**C10** - A cached token rejected with 401 is replaced and the call repeated once (AUTH-08)
Proof: run rspec | replaces a cached token rejected with 401 and repeats the call once

**C11** - A 401 on a fresh token fails and removes it from the cache (AUTH-09)
Proof: run rspec | reports a 401 on a fresh token and deletes it from the cache

**C12** - A request with no response in time is reported with the Faraday exception class (AUTH-10)
Proof: run rspec | reports a request that gets no response in time with the Faraday exception class

**C13** - Each request waits at most 30 seconds to connect and to read (AUTH-11)
Proof: run rspec | waits at most 30 seconds to connect and to read each response

**C14** - The key and the token stay out of the output, the Rails log and the cache keys (AUTH-12)
Proof: run rspec | keeps the API key and the bearer token out of the output, the Rails log and the cache keys

**C15** - The suite refuses real connections made through Faraday (AUTH-13)
Proof: run rspec | refuses real HTTP connections through Faraday during the suite

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`
