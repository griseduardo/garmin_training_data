# Refactoring Part 2 Specification

**Approved**: 2026-12-29 - user: "Aprovo com os padrões"

## Problem Statement

The repository carries more process than it needs. The lessons of past features sit in `.specs/LESSONS.md` and `.specs/lessons.json`, local files no session reads; `.specs/STATE.md` is versioned on GitHub although it is a working log; and `garmin:check_connection` duplicates what `garmin:sync` and the sync endpoints already exercise, while holding the only tests of `Garmin::Client`.

## Goals

- [ ] The lessons live in CLAUDE.md, and no lessons file is created again.
- [ ] `.specs/STATE.md` exists only on the developer's machine.
- [ ] `garmin:check_connection` is gone, and every `Garmin::Client` behaviour its spec proved is still proven.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Removing `.specs/STATE.md` from the git history | Needs a history rewrite and a force push; the issue asks that it no longer appears in the repository |
| Editing the specs of past features under `.specs/features/` that mention `garmin:check_connection` | They record what was built then |
| Changing `garmin:sync`, `garmin:first_start_sync`, the sync endpoints or `Garmin::Client` | Issue #29 removes only the check task |
| Moving the failure-message tests to the Client spec | `spec/requests/activity_types_sync_spec.rb` and `spec/requests/activities_sync_spec.rb` already prove each message through the 502 responses |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | `.specs/STATE.md` is deleted from the developer's machine when it leaves git | CLEAN-07 |
| N2 | `garmin:sync`, `garmin:first_start_sync` or the sync endpoints stop working | CLEAN-25 |
| N3 | The suite makes a real call to Garmin | CLEAN-24 |
| N4 | `.env` or a Garmin key enters a commit | CLEAN-26 |

## External behavior

None - the change removes a rake task and moves tests; every Garmin call stays stubbed with WebMock, and no request the app sends changes.

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| `Garmin::ConnectionCheck` | Deleted with the task (CLEAN-10) | Only `garmin:check_connection` calls it; it would be dead code | y - Q5 |
| `.gitignore` lines for `/.specs/LESSONS.md` and `/.specs/lessons.json` | Kept (CLEAN-04) | If a tool ever writes them again they still stay out of GitHub | y - Q5 |
| Size | No design.md, no tasks.md; two slices: S1 lessons and STATE.md (CLEAN-01 to CLEAN-08), S2 task removal and Client spec (CLEAN-09 to CLEAN-26) | No architectural choice; the Client spec reuses the stubs of the spec it replaces | y - Q5 |

**Open questions:** none - all resolved or logged above.

## Answers

- Q1 What happens to the tests of `garmin_check_connection_spec.rb`: "Migrar os do Client (Recomendado)" - criteria CLEAN-11 to CLEAN-24
- Q2 Which lessons go to CLAUDE.md: "L-002 a L-006 (Recomendado),Incluir também L-001" - criteria CLEAN-01
- Q3 What to remove of LESSONS.md and lessons.json: "apagar os dois e colocar no CLAUDE.md para não serem gerados novamente" - criteria CLEAN-02, CLEAN-03
- Q4 What must never happen: "Minha lista (Recomendado)" - N1 to N4; criteria CLEAN-07, CLEAN-24, CLEAN-25, CLEAN-26
- Q5 `Garmin::ConnectionCheck` deleted, lessons `.gitignore` lines kept, two slices without tasks.md: "Aprovo com os padrões" - criteria CLEAN-04, CLEAN-10; Assumptions
- Q6 Requirement IDs in test names, asked during S2: "remover dos testes o texto CLEAN-número, e colocar no CLAUDE.md para não colocar essas tags" - criteria CLEAN-27; checks C12, C13 prove the tested criteria by running their spec files


## User Stories

### P1: Lessons in CLAUDE.md ⭐ MVP

**User Story**: As the developer working with Claude, I want the lessons of past features in CLAUDE.md so that every session reads them and no separate lessons file exists.

**Why P1**: First point of issue #29.

**Acceptance Criteria** (each line is one EARS pattern, and starts with its requirement ID):

1. **CLEAN-01** The CLAUDE.md SHALL have a `## Lessons` section holding one rule for each of the lessons L-001 to L-006: never start a line in `## Checks` with `C<n>` nor write the literal `**Walked:**` marker in prose; a `ruby -e` run in the `web` container passes `-rbundler` before using Bundler APIs; after a gem major bump, boot every environment before committing and ask how to replace any transitive dependency it dropped; reject CR and LF in a secret before putting it in an HTTP header; run the real entry point once outside the suite, because WebMock loads `net/http` and hides a missing require; a "non-empty string" is checked with `String#empty?`, never `present?` or `blank?`.
2. **CLEAN-02** The files `.specs/LESSONS.md` and `.specs/lessons.json` SHALL not exist in the working tree.
3. **CLEAN-03** The CLAUDE.md SHALL state that `.specs/LESSONS.md` and `.specs/lessons.json` are never created, that the spec-driven skill's `lessons.py` is never run, and that a new lesson is added as a rule under `## Lessons` instead.
4. **CLEAN-04** The `.gitignore` SHALL keep the lines `/.specs/LESSONS.md` and `/.specs/lessons.json`.

**Independent Test**: `ls .specs` shows no lessons file, and CLAUDE.md `## Lessons` holds six rules and the rule against generating the files.

---

### P1: STATE.md only on the developer's machine ⭐ MVP

**User Story**: As the developer, I want `.specs/STATE.md` out of the repository so that the working log stays local.

**Why P1**: Second point of issue #29.

**Acceptance Criteria**:

5. **CLEAN-05** The `.gitignore` SHALL hold the line `/.specs/STATE.md`.
6. **CLEAN-06** The tree of the slice's commit SHALL not hold `.specs/STATE.md`, so the GitHub repository no longer shows it once that commit is pushed.
7. **CLEAN-07** WHEN the slice is committed THEN `.specs/STATE.md` SHALL still exist in the working tree with its `## Decisions` section, holding AD-001 and an AD-002 recording that STATE.md is local only.
8. **CLEAN-08** The CLAUDE.md SHALL describe `.specs/STATE.md` as a local file that git ignores, and SHALL state that `.specs/` is tracked in git except `STATE.md` and the lessons files.

**Independent Test**: `git ls-files .specs/STATE.md` prints nothing and `cat .specs/STATE.md` still shows the decisions.

---

### P1: Remove `garmin:check_connection` and keep the Client proven ⭐ MVP

**User Story**: As the developer, I want the check task gone so that only the sync tasks remain, with every `Garmin::Client` behaviour still under test.

**Why P1**: Third point of issue #29.

**Acceptance Criteria**:

9. **CLEAN-09** WHEN the rake tasks load THEN the system SHALL define `garmin:sync` and `garmin:first_start_sync` and SHALL not define `garmin:check_connection`.
10. **CLEAN-10** The application SHALL hold no `Garmin::ConnectionCheck` class and no `app/services/garmin/connection_check.rb`.
11. **CLEAN-11** The file `spec/tasks/garmin_check_connection_spec.rb` SHALL not exist, and CLAUDE.md `## Layout` SHALL name only `garmin:sync` and `garmin:first_start_sync` in `lib/tasks/garmin.rake`.
12. **CLEAN-12** WHEN `Garmin::Client#activity_types` runs with an empty cache THEN the system SHALL send the API key, as `Authorization: ApiKey <key>`, only to the token URL.
13. **CLEAN-13** WHEN `Garmin::Client#activity_types` requests the activity types THEN the system SHALL send the stripped token as `Authorization: Bearer <token>` and `Accept: application/json`.
14. **CLEAN-14** WHEN the cache holds no token THEN `Garmin::Client` SHALL request one and store it under `garmin/access_token/<SHA-256 of the key>`, expiring one hour before its `exp`.
15. **CLEAN-15** WHEN the cache holds a reusable token THEN `Garmin::Client` SHALL use it as bearer without a token request.
16. **CLEAN-16** IF the token is not a JWT with a future `exp` THEN `Garmin::Client` SHALL raise `Garmin::Client::InvalidTokenError` without caching it.
17. **CLEAN-17** IF the token has one hour or less left THEN `Garmin::Client` SHALL use it as bearer without caching it.
18. **CLEAN-18** IF the activity types request answers 401 with a cached token THEN `Garmin::Client` SHALL request a new token and repeat the call once.
19. **CLEAN-19** IF the activity types request answers 401 with a fresh token THEN `Garmin::Client` SHALL delete the token from the cache and raise `Garmin::Client::RequestError` with status 401.
20. **CLEAN-20** IF the token request answers a status other than 2xx THEN `Garmin::Client` SHALL raise `Garmin::Client::AuthenticationError`, request no activity types and leave the cache without a token.
21. **CLEAN-21** The `Garmin::Client` connection SHALL wait at most 30 seconds to connect and 30 seconds to read each response.
22. **CLEAN-22** IF the token holds a CR or LF THEN `Garmin::Client` SHALL raise before requesting the activity types.
23. **CLEAN-23** The system SHALL keep the API key and the token out of the Rails log and the cache keys on every outcome of `Garmin::Client#activity_types`.
24. **CLEAN-24** The suite SHALL refuse real HTTP connections to external hosts, through `Net::HTTP` and through Faraday, and the application code SHALL use no `Net::HTTP`.
25. **CLEAN-25** The examples of `spec/tasks/garmin_sync_spec.rb`, `spec/tasks/garmin_first_start_sync_spec.rb`, `spec/requests/activity_types_sync_spec.rb` and `spec/requests/activities_sync_spec.rb` SHALL stay as they are at `998b13d` and SHALL pass.
26. **CLEAN-26** The commits of this feature SHALL track no file named `.env` or `.env.*` and SHALL hold no Garmin key or token value.

27. **CLEAN-27** The CLAUDE.md SHALL state that test names carry no requirement ID tag, and no test name under `spec/` SHALL start with a requirement ID such as `CLEAN-12`.

**Independent Test**: `bin/rails -T garmin` lists two tasks, and `bundle exec rspec spec/services/garmin/client_spec.rb` passes.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/29 - the three changes and the acceptance criteria
- `spec/tasks/garmin_check_connection_spec.rb` at `998b13d` - the Client behaviours CLEAN-12 to CLEAN-24 keep proven
- `.specs/LESSONS.md` at the start of this feature - the lessons L-001 to L-006 of CLEAN-01

## Checks

Each check is one command run alone at the repository root, judged by its exit code, with Docker running and after `docker compose build`.

**C1** - Six lesson rules under `## Lessons` (CLEAN-01)
Proof: `for t in 'C<n>' 'rbundler' 'major' 'CR' 'WebMock' 'empty?'; do sed -n '/^## Lessons/,/^## [^L]/p' CLAUDE.md | grep -qF "$t" || exit 1; done`

**C2** - No lessons file left (CLEAN-02)
Proof: `test ! -e .specs/LESSONS.md && test ! -e .specs/lessons.json`

**C3** - The rule against generating the lessons files (CLEAN-03)
Proof: `sed -n '/^## Lessons/,/^## [^L]/p' CLAUDE.md | grep -qF 'lessons.py' && grep -qF '.specs/lessons.json' CLAUDE.md && grep -qF '.specs/LESSONS.md' CLAUDE.md`

**C4** - Lessons files still ignored (CLEAN-04)
Proof: `grep -qx '/.specs/LESSONS.md' .gitignore && grep -qx '/.specs/lessons.json' .gitignore`

**C5** - STATE.md ignored (CLEAN-05)
Proof: `grep -qx '/.specs/STATE.md' .gitignore`

**C6** - STATE.md out of the committed tree (CLEAN-06)
Proof: `test -z "$(git ls-tree -r --name-only HEAD -- .specs/STATE.md)"`

**C7** - STATE.md still on disk with both decisions (CLEAN-07)
Proof: `grep -q '^## Decisions' .specs/STATE.md && grep -q '^### AD-001' .specs/STATE.md && grep -q '^### AD-002' .specs/STATE.md`

**C8** - CLAUDE.md describes STATE.md as local (CLEAN-08)
Proof: `grep -F 'STATE.md' CLAUDE.md | grep -qiE 'local|ignore'`

**C9** - Sync specs unchanged and green (CLEAN-25)
Proof: `git diff --quiet 998b13d HEAD -- spec/tasks/garmin_sync_spec.rb spec/tasks/garmin_first_start_sync_spec.rb spec/requests/activity_types_sync_spec.rb spec/requests/activities_sync_spec.rb && docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec spec/tasks/garmin_sync_spec.rb spec/tasks/garmin_first_start_sync_spec.rb spec/requests/activity_types_sync_spec.rb spec/requests/activities_sync_spec.rb"`

**C10** - No `.env` tracked and no key in the feature's commits (CLEAN-26)
Proof: `! git ls-files | grep -qE '(^|/)\.env' && ! git diff 998b13d HEAD | grep -qE '^\+.*(ApiKey|Bearer) [A-Za-z0-9_.-]{20,}'`

**C11** - Layout names only the two sync tasks, and the check spec is gone (CLEAN-11)
Proof: `test ! -e spec/tasks/garmin_check_connection_spec.rb && ! grep -qF 'check_connection' CLAUDE.md && grep -qF 'garmin:first_start_sync' CLAUDE.md`

**C12** - No requirement ID in test names, and the rule in CLAUDE.md (CLEAN-27)
Proof: `! grep -rqE '^\s*it "[A-Z]+-[0-9]+ ' spec && grep -qF 'requirement ID tag' CLAUDE.md`

**C13** - Task and Client specs green (CLEAN-09, CLEAN-10, CLEAN-12, CLEAN-13, CLEAN-14, CLEAN-15, CLEAN-16, CLEAN-17, CLEAN-18, CLEAN-19, CLEAN-20, CLEAN-21, CLEAN-22, CLEAN-23, CLEAN-24)
Proof: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec spec/tasks/garmin_tasks_spec.rb spec/services/garmin/client_spec.rb"`

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`
