# CLAUDE.md

## Overview

Rails 8.1 API (Ruby 4.0.10, PostgreSQL 19) that imports the activity types and activities of a Garmin Connect account through the Garmin Connect Personal API and lists them as JSON. Everything runs in Docker Compose: the `db` service (PostgreSQL) and the `web` service (the app, built from `Dockerfile.dev`, with the repository mounted at `/rails`).

## Commands

Run every command from the repository root.

- Start the app: `docker compose up --build`
- Stop the app: `docker compose down`
- Tests: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec"`
- Lint: `docker compose run --rm --no-deps web bin/rubocop`
- Security scans: `docker compose run --rm --no-deps web bin/brakeman --no-pager` and `docker compose run --rm --no-deps web bin/bundler-audit`

## Layout

- `app/controllers` - JSON endpoints for activity types and activities (listing and sync); `ApplicationController` turns Garmin failures into `502` responses.
- `app/services/garmin` - the Garmin Connect Personal API client (`Client`, built on Faraday) and the sync services that write to the database.
- `app/models` - `ActivityType` and `Activity`.
- `lib/tasks/garmin.rake` - `garmin:sync` and `garmin:first_start_sync`; `bin/docker-dev-start` runs the last one on every start of the `web` service.
- `spec` - RSpec suite: request, model, service and task specs, FactoryBot factories, WebMock stubs for every Garmin call.
- `docs/api.md` - the documentation of every endpoint: parameters, responses and errors.
- `.specs` - spec-driven feature specs; the decision log `.specs/STATE.md` is a local file that git ignores.

## Conventions

- Code, file names, commit messages and branch names are in English.
- No comments in code: names and small single-purpose methods carry the meaning.
- The app reads the Garmin key from the `GARMIN_API_KEY` environment variable, set in `.env` as `GARMIN_API_KEY=<your-key>`. Never read, print or commit `.env` or any key, token or credential.
- Tests never reach the real Garmin API: stub each call with WebMock.
- Whenever an endpoint is created or changed - its route, parameters, response fields or error messages - check `docs/api.md` and update it in the same commit.
- Test names describe the behaviour in plain words and never carry a requirement ID tag such as `CLEAN-12`.
- `.specs/` is tracked in git and committed with the code of each slice (AD-001), except `.specs/STATE.md` and the lessons files, which git ignores (AD-002).

## Lessons

- Never start a line in a spec's `## Checks` with `C<n>` nor write the literal `**Walked:**` marker in prose: `check_proofs.py` reads them as a check and as the user's walk.
- A `ruby -e` run in the `web` container passes `-rbundler` before using Bundler APIs.
- After a gem major bump, boot every environment before committing, and ask how to replace any transitive dependency it dropped (image_processing 2.x drops ruby-vips).
- Reject CR and LF in a secret before putting it in an HTTP header: `Net::HTTP` raises an `ArgumentError` whose message echoes the header value.
- Run the real entry point once outside the suite: WebMock loads `net/http` in tests and hides a missing require.
- A "non-empty string" is checked with `String#empty?`, never `present?` or `blank?`, which also reject whitespace-only strings.
- New lessons are added here as rules. Never create `.specs/LESSONS.md` or `.specs/lessons.json`, and never run the spec-driven skill's `lessons.py`.
