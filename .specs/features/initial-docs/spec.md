# Initial Docs Specification

**Approved**: 2026-12-29 - user: "Aprovo a spec"

## Problem Statement

The repository has only the README that `rails new` generated and no CLAUDE.md. Someone who finds the repo cannot tell what the app does, what it runs on, or how to start it with their own Garmin key; Claude starts every session without the project's commands and conventions.

## Goals

- [ ] A reader goes from a fresh clone to the app answering on `http://localhost:3000` by following README.md alone.
- [ ] CLAUDE.md gives Claude the commands, layout and conventions of the project.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Documenting the endpoints (routes, parameters, responses) | Q3: "endpoint vai seguir outra ideia de documentação" |
| Documenting the `garmin:*` rake tasks | Q3: "testes e lint somente" |
| Brakeman and bundler-audit in the README | Q3: "testes e lint somente" |
| Running without Docker (Ruby and PostgreSQL on the host) | Q2: "Só Docker Compose" |
| Deployment with Kamal | Not asked in issue #27 |
| Changing any code, config or `.gitignore` | Issue #27 scope is the two files |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | A real Garmin key, token or other secret value appears in README.md or CLAUDE.md | DOCS-09 |

## External behavior

| Behavior relied on | Verified by | Evidence |
| --- | --- | --- |
| The Personal API Key page of Garmin Connect creates a key through the steps "Select Create Key" to "Select Done", and shows the key once | doc | Issue #27 body, steps copied from Garmin; https://connect.garmin.com/app/settings/personalApiToken |
| Docker Compose reads `.env` in the project directory and interpolates `${GARMIN_API_KEY}` in `compose.yaml` | doc | https://docs.docker.com/compose/how-tos/environment-variables/variable-interpolation/ ("Compose reads the .env file in the project directory by default") |
| `bin/docker-dev-start` prepares the database, runs `garmin:first_start_sync` and serves on `0.0.0.0:3000` | test | `bin/docker-dev-start`; `spec/tasks/garmin_first_start_sync_spec.rb` proves the sync runs only when no activity type is stored |

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Content of CLAUDE.md | Overview, commands (run, tests, lint), layout (controllers, `app/services/garmin`, models, rake tasks, `.specs/`), conventions (code in English, no comments, `.env` never read or committed, `.specs/` tracked per AD-001) | Issue #27 delegates it: "O conteúdo do CLAUDE.md fica a critério de quem implementar" | y - delegated in issue #27 |
| Placeholder for the key | `GARMIN_API_KEY=<your-key>` | Shows the line format without a value; carries N1 | y - follows from Q4 |
| Size | No design.md, no tasks.md; one slice | Two Markdown files, no architectural choice | y - follows from issue #27 scope |

**Open questions:** none - all resolved or logged above.

## Answers

- Q1 Language of README.md and CLAUDE.md: "Inglês (Recommended)" - criteria DOCS-01 to DOCS-08
- Q2 Docker Compose only or also without Docker: "Só Docker Compose (Recommended)" - criteria DOCS-05, DOCS-06; Out of Scope (running without Docker)
- Q3 What else the README carries: "testes e lint somente, endpoint vai seguir outra ideia de documentação" - criteria DOCS-07; Out of Scope (endpoints, rake tasks, Brakeman and bundler-audit)
- Q4 What must never happen: "Chave real nos docs (Recommended)" - criteria DOCS-09; N1

## User Stories

### P1: Run the app from the README ⭐ MVP

**User Story**: As someone who finds the repository, I want a README that tells me what the app is and how to run it with my own Garmin key so that I get it running without reading the code.

**Why P1**: It is the core of issue #27.

**Acceptance Criteria** (each line is one EARS pattern, and starts with its requirement ID):

1. **DOCS-01** The README.md at the repository root SHALL be written in English and SHALL open with a summary stating that the app is a Rails API that imports the activity types and activities of a Garmin Connect account through the Garmin Connect Personal API, stores them in PostgreSQL and lists them as JSON.
2. **DOCS-02** The README.md SHALL have a `## Stack` section naming Ruby 4.0.10, Rails 8.1 in API mode, PostgreSQL 19, Faraday, Docker Compose, RSpec with FactoryBot and WebMock, and RuboCop.
3. **DOCS-03** The README.md SHALL list, as numbered steps in this order, the seven Garmin steps of issue #27, from "Go to the Personal API Key page while logged in to your Garmin Connect Web account" linking https://connect.garmin.com/app/settings/personalApiToken to "Select Done".
4. **DOCS-04** The README.md SHALL tell the reader to create a `.env` file at the repository root holding the line `GARMIN_API_KEY=<your-key>`, and SHALL state that `.env` is ignored by git.
5. **DOCS-05** The README.md SHALL tell the reader to run `docker compose up --build`, and SHALL state that the first start prepares the database, imports the activity types and activities of the account, and serves the app on `http://localhost:3000`, with `http://localhost:3000/up` answering 200.
6. **DOCS-06** The README.md SHALL tell the reader to stop the app with `docker compose down`.
7. **DOCS-07** The README.md SHALL have a `## Tests and lint` section giving `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec"` for the tests and `docker compose run --rm --no-deps web bin/rubocop` for the lint, and each command SHALL exit 0 at the slice's commit as written.

**Independent Test**: From the repository root, `docker compose up --build` with a `.env` built as DOCS-04 says, then `curl -fsS http://localhost:3000/up` returns 200.

---

### P1: Project context for Claude ⭐ MVP

**User Story**: As the developer working with Claude on this repo, I want a CLAUDE.md so that each session starts knowing the commands, layout and conventions.

**Why P1**: Named in issue #27.

**Acceptance Criteria**:

8. **DOCS-08** The CLAUDE.md at the repository root SHALL be written in English and SHALL have the sections `## Overview`, `## Commands`, `## Layout` and `## Conventions`, with `## Commands` holding the run, test and lint commands of DOCS-05 and DOCS-07.
9. **DOCS-09** IF README.md or CLAUDE.md mentions `GARMIN_API_KEY=` THEN the line SHALL read `GARMIN_API_KEY=<your-key>`, and neither file SHALL hold any key, token or password value.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/27 - the scope, the Garmin steps and the acceptance criteria
- `compose.yaml`, `Dockerfile.dev`, `bin/docker-dev-start`, `Gemfile`, `.ruby-version` - the stack and the run path the README describes

## Checks

Each check is one command run alone at the repository root, judged by its exit code, with Docker running and after `docker compose build`.

**C1** - README opens with the summary, in English (DOCS-01)
Proof: `head -5 README.md | grep -q '^# ' && grep -qi 'Rails API' README.md && grep -q 'Garmin Connect Personal API' README.md && grep -q 'PostgreSQL' README.md && grep -q 'JSON' README.md && ! grep -q 'This README would normally' README.md`

**C2** - Stack section names each piece (DOCS-02)
Proof: `sed -n '/^## Stack/,/^## /p' README.md | grep -q 'Ruby 4.0.10' && sed -n '/^## Stack/,/^## /p' README.md | grep -q 'Rails 8.1' && for t in 'API' 'PostgreSQL 19' 'Faraday' 'Docker Compose' 'RSpec' 'FactoryBot' 'WebMock' 'RuboCop'; do sed -n '/^## Stack/,/^## /p' README.md | grep -q "$t" || exit 1; done`

**C3** - The seven Garmin steps, in order, with the link (DOCS-03)
Proof: `grep -q 'https://connect.garmin.com/app/settings/personalApiToken' README.md && test "$(grep -nE '^[0-9]+\. .*(Personal API Key page|Select Create Key|Terms and Conditions|expiration period|Select Create$|displayed once|Select Done)' README.md | cut -d: -f1 | tr '\n' ' ')" = "$(grep -nE '^[0-9]+\. .*(Personal API Key page|Select Create Key|Terms and Conditions|expiration period|Select Create$|displayed once|Select Done)' README.md | cut -d: -f1 | sort -n | tr '\n' ' ')" && test "$(grep -cE '^[0-9]+\. .*(Personal API Key page|Select Create Key|Terms and Conditions|expiration period|Select Create$|displayed once|Select Done)' README.md)" = 7`

**C4** - `.env` with the placeholder, ignored by git (DOCS-04)
Proof: `grep -qF 'GARMIN_API_KEY=<your-key>' README.md && grep -q '\.env' README.md && grep -qi 'ignored by git' README.md`

**C5** - Run command and what the first start does (DOCS-05)
Proof: `grep -qF 'docker compose up --build' README.md && grep -qF 'http://localhost:3000' README.md && grep -qF 'http://localhost:3000/up' README.md && grep -qi 'activity types and activities' README.md`

**C6** - Stop command (DOCS-06)
Proof: `grep -qF 'docker compose down' README.md`

**C7** - Tests and lint commands, written and green (DOCS-07)
Proof: `sed -n '/^## Tests and lint/,/^## /p' README.md | grep -qF 'docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec"' && sed -n '/^## Tests and lint/,/^## /p' README.md | grep -qF 'docker compose run --rm --no-deps web bin/rubocop' && docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec" && docker compose run --rm --no-deps web bin/rubocop`

**C8** - CLAUDE.md sections and commands (DOCS-08)
Proof: `for s in '## Overview' '## Commands' '## Layout' '## Conventions'; do grep -qx "$s" CLAUDE.md || exit 1; done && sed -n '/^## Commands/,/^## /p' CLAUDE.md | grep -qF 'docker compose up --build' && sed -n '/^## Commands/,/^## /p' CLAUDE.md | grep -qF 'bundle exec rspec' && sed -n '/^## Commands/,/^## /p' CLAUDE.md | grep -qF 'bin/rubocop'`

**C9** - No secret value in either file (DOCS-09)
Proof: `! grep -hE 'GARMIN_API_KEY=' README.md CLAUDE.md | grep -vqF 'GARMIN_API_KEY=<your-key>' && ! grep -qiE '(token|password|secret|key)[^ ]*[=:] *[A-Za-z0-9_-]{20,}' README.md CLAUDE.md`

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`
