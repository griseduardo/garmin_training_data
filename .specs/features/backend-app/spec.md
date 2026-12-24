# Backend App Specification

**Approved**: 2026-12-24 - user: "os pontos de confirmação pode aconfirmar e aprovar a spec"

## Problem Statement

The Garmin Connect data has no place to live. A Ruby on Rails backend with Postgres will store it and expose it by API to a Next front end that does not exist yet. This feature creates only that base app, empty of functionality, so later issues build on it.

## Goals

- [ ] A Rails app in API-only mode lives at the root of the repository and boots against Postgres with one command.
- [ ] The app carries nothing beyond the generated structure, the Docker setup and the RSpec setup.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Models, migrations, controllers or routes of the domain | Issue #2: "Começar o desenvolvimento do app em si" is out of scope |
| Integration with the Garmin Connect API | Later issue |
| The Next front end | It lives in a separate repository |
| Production deploy (Kamal, hosting, CI) | Not asked in issue #2 |
| Authentication, CORS configuration | Comes with the first endpoint the front consumes |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | A secret (`config/master.key`, `config/credentials.yml.enc`, `.kamal/secrets`, a `.env` file or a database password) is committed to the repository | BACK-06 |

## External behavior

None - the app touches no third party; Garmin Connect integration is out of scope.

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Medium scope | No design.md and no tasks.md; two implicit slices | One generator run plus Docker and RSpec setup; no architectural choice left open | y - follows from Q1-Q4 |
| Implicit-requirement dimensions | Secrets handling only (BACK-06); remaining dimensions N/A for this scope | No endpoint, no data, no external call | y - follows from issue #2 scope |

**Open questions:** none - all resolved or logged above.

## Answers

- Q1 Where the Rails app lives: "Pasta backend/ (Recommended)", then replaced by "na verdade não precisa de separação por pasta backend e front, pois serão repositórios diferentes" - criteria BACK-01, BACK-04; Out of Scope (Next front end)
- Q2 Rails mode: "API-only (Recommended)" - criteria BACK-02
- Q3 How to run locally: "Tudo em Docker Compose (Recommended)" - criteria BACK-04, BACK-05
- Q4 Test framework: "RSpec" - criteria BACK-07
- Q5 Versions Ruby 4.0, Rails 8.1.4.1, Postgres 19 (Ruby 4.1 has no official Docker image yet; checked 2026-12-24): "os pontos de confirmação pode aconfirmar e aprovar a spec" - criteria BACK-04, BACK-09
- Q6 Must never list only N1 (master.key or a database password committed): "os pontos de confirmação pode aconfirmar e aprovar a spec" - criteria BACK-06
- Q8 Secrets through environment variables instead of Rails credentials, as the open Rails apps checked (once-campfire, fizzy, rubygems.org, mastodon) do: "se basear em variáveis de ambiente mesmo" - criteria BACK-06, BACK-10; N1
- Q9 Tests of the generated setup in `spec/setup/` (BACK-01, BACK-02, BACK-03, BACK-04, BACK-07, BACK-09), before the first commit: "remover os testes em spec/setup" - criteria BACK-01, BACK-02, BACK-03, BACK-04, BACK-07, BACK-09 lose their automated test; proven by checks C1-C4, C7, C9 (Q11)
- Q10 Requirement ID in the test name of the health check: "remover BACK-05 do texto do teste" - criteria BACK-05 loses its proof by name; proven by check C5 (Q11)
- Q11 How requirements without an ID in a test name are proven: "Checagens manuais" - checks C1-C10 cover BACK-01 to BACK-10
- Q7 `.specs/` tracked in git, committed with the code: "os pontos de confirmação pode aconfirmar e aprovar a spec" - AD-001

## User Stories

### P1: Empty Rails API backend on Postgres ⭐ MVP

**User Story**: As the developer of garmin_training_data, I want an empty Rails API app on Postgres that runs in Docker so that the next issues start building features right away.

**Why P1**: Every later backend issue depends on it.

**Acceptance Criteria** (each line is one EARS pattern, and starts with its requirement ID):

1. **BACK-01** The repository SHALL hold the Rails application at its root, with `config/application.rb` defining it and no `backend/` or `frontend/` folder.
2. **BACK-02** The application SHALL run with `config.api_only` set to `true`.
3. **BACK-03** The application SHALL use the `postgresql` adapter in the development, test and production entries of `config/database.yml`, and the test suite SHALL run against a Postgres connection.
4. **BACK-04** WHEN the developer runs `docker compose up` at the repository root THEN the system SHALL start a Postgres 19 container and the Rails server, with no Ruby or Postgres installed on the host.
5. **BACK-05** WHEN the Rails server is up and a client requests `GET /up` THEN the system SHALL respond with HTTP status 200.
6. **BACK-06** The repository SHALL NOT track `config/master.key`, `config/credentials.yml.enc`, `.kamal/secrets` or any `.env` file, and `config/database.yml` SHALL read the database password from an environment variable instead of a literal value.
7. **BACK-07** The application SHALL use RSpec as its test framework, with no `test/` folder left from the generator.
8. **BACK-08** The application SHALL define no models besides `ApplicationRecord`, no controllers besides `ApplicationController`, no migrations, and no routes besides the generated `/up` health check.
9. **BACK-09** The application SHALL run on Ruby 4.0 and Rails 8.1.4.1.
10. **BACK-10** WHILE running in production the application SHALL take `secret_key_base` from the `SECRET_KEY_BASE` environment variable, with no Rails credentials file in the repository.

**Independent Test**: At the repository root, `docker compose up` starts both containers, `curl -i localhost:3000/up` answers 200, and the RSpec suite passes inside the container.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/2 - the scope, the acceptance criteria and the out-of-scope line


## Checks

Each check is one command run alone at the repository root, judged by its exit code, with Docker Desktop running.

**C1** - The Rails application lives at the repository root (BACK-01)
Proof: `test -f config/application.rb && test ! -e backend && test ! -e frontend`

**C2** - The application runs in API-only mode (BACK-02)
Proof: `docker compose run --rm --no-deps web bin/rails runner 'exit(Rails.application.config.api_only == true ? 0 : 1)'`

**C3** - Every environment uses the postgresql adapter and the test suite connects to Postgres (BACK-03)
Proof: `docker compose run --rm -e RAILS_ENV=test web bin/rails runner 'c = YAML.safe_load(ERB.new(File.read("config/database.yml")).result, aliases: true); dbs = [c["development"], c["test"], *c["production"].values]; exit(dbs.all? { |d| d["adapter"] == "postgresql" } && ActiveRecord::Base.connection.adapter_name == "PostgreSQL" ? 0 : 1)'`

**C4** - `docker compose up` starts a Postgres 19 container and the Rails server (BACK-04)
Proof: `docker compose up -d --wait; docker compose exec -T db psql -U postgres -tAc "SHOW server_version_num" | grep -q "^19" && docker compose ps --status running --services | grep -qx web; status=$?; docker compose down; exit $status`

**C5** - `GET /up` answers HTTP status 200 (BACK-05)
Proof: run rspec | responds to GET /up with HTTP status 200

**C6** - No secret file is tracked and the database password comes from the environment (BACK-06)
Proof: `test -z "$(git ls-files config/master.key config/credentials.yml.enc .kamal/secrets '.env*')" && grep -q 'password: <%= ENV\["GARMIN_TRAINING_DATA_DATABASE_PASSWORD"\] %>' config/database.yml && ! grep -qE '^\s+password:\s*[^<[:space:]]' config/database.yml`

**C7** - RSpec is the test framework and no `test/` folder exists (BACK-07)
Proof: `test -f .rspec && test -f spec/rails_helper.rb && test ! -e test && grep -q "^    rspec-rails " Gemfile.lock`

**C8** - No models, controllers, migrations or routes beyond the generated ones (BACK-08)
Proof: `test "$(ls app/models)" = "$(printf 'application_record.rb\nconcerns')" && test "$(ls app/controllers)" = "$(printf 'application_controller.rb\nconcerns')" && test ! -d db/migrate && test "$(grep -cvE '^\s*(#|$)' config/routes.rb)" = 3 && grep -q 'get "up" => "rails/health#show", as: :rails_health_check' config/routes.rb`

**C9** - The application runs on Ruby 4.0 and Rails 8.1.4.1 (BACK-09)
Proof: `docker compose run --rm --no-deps web bin/rails runner 'exit(RUBY_VERSION.start_with?("4.0.") && Rails.version == "8.1.4.1" ? 0 : 1)'`

**C10** - In production `secret_key_base` comes from `SECRET_KEY_BASE`, and no credentials file is tracked (BACK-10)
Proof: `docker compose run --rm --no-deps -e RAILS_ENV=production -e SECRET_KEY_BASE=check-value web bin/rails runner 'exit(Rails.application.secret_key_base == "check-value" ? 0 : 1)' && test -z "$(git ls-files 'config/credentials*')"`

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`
