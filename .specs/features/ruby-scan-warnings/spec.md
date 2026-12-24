# Ruby Scan Warnings Specification

**Approved**: 2026-12-24 - user: "Aprovo a spec"

## Problem Statement

The `scan_ruby` job of the CI workflow fails on `main` (run 51649404276, job 159651317297, commit `1c5e781`). Brakeman passes; the step `bin/bundler-audit` exits 1 because `image_processing` 1.14.0 carries two critical advisories, GHSA-jm85-wxjw-3vv5 and GHSA-v99p-m5vm-fqqc. Until the gem is fixed, every push to `main` and every pull request shows a red security scan.

## Goals

- [ ] `bin/bundler-audit` and `bin/brakeman` both exit 0 at the repository root, inside the `web` container.
- [ ] The app still boots and the RSpec suite still passes after the fix.
- [ ] The `scan_ruby` job on GitHub Actions finishes green for the pushed fix, as the user sees it.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Removing `image_processing` or Active Storage | Q1: "Atualizar para ~> 2.3" |
| Adding `mini_magick` | The app processes variants with vips, as the generated `variant_processor` default says |
| Installing `libvips` in `Dockerfile.dev` | The dev image had no `libvips` before this change either; Active Storage logs a warning there at boot, as it did at `1c5e781` |
| RuboCop findings of the `lint` job | Issue #7 names only ruby-scan |
| Advisories published after the verification run | bundler-audit reads the advisory database of the day it runs; a later advisory is a new issue |

---

## Must never

| # | Must never | Criterion |
| --- | --- | --- |
| N1 | The advisories are silenced by adding them to the `ignore` list of `config/bundler-audit.yml` instead of being fixed | SCAN-04 |
| N2 | The app stops booting or the RSpec suite stops passing | SCAN-05, SCAN-06 |

## External behavior

| Behavior relied on | Verified by | Evidence |
| --- | --- | --- |
| `bin/bundler-audit` downloads ruby-advisory-db when the container has none, and with `check --update` refreshes it before checking | sandbox | 2026-12-24: `docker compose run --rm --no-deps web bin/bundler-audit` printed "Download ruby-advisory-db ..." (1554 advisories, commit e65ef15) and then the two `image_processing` advisories |
| image_processing 2.3.1 fixes GHSA-jm85-wxjw-3vv5 (fixed in >= 2.0.3) and GHSA-v99p-m5vm-fqqc (fixed in >= 2.0.1) | doc | bundler-audit output on 2026-12-24 ("Solution: update to '>= 2.0.3'" / "'>= 2.0.1'"); https://github.com/janko/image_processing/blob/master/CHANGELOG.md |
| image_processing 2.x wraps any `LoadError` of `require "vips"` - a missing `libvips` included - into "ImageProcessing::Vips requires the ruby-vips gem"; Active Storage logs it as a warning and boots | sandbox | 2026-12-24: `lib/image_processing/vips.rb` lines 3-5 in the container; boot in the dev image (no `libvips`) printed the warning and exited 0 |
| `gem "ruby-vips"` without `require: false` makes `Bundler.require` load `libvips` at boot and crash where it is missing | sandbox | 2026-12-24: `bin/rails runner` in the dev image raised `Bundler::GemRequireError` "Could not open library 'libvips.so.42'" |
| image_processing 2.x has no runtime dependency and requires Ruby >= 3.2; `mini_magick` and `ruby-vips` became soft dependencies in 2.0.0 | doc | https://rubygems.org/api/v2/rubygems/image_processing/versions/2.3.1.json (runtime: [], ruby >= 3.2), checked 2026-12-24; CHANGELOG 2.0.0 |

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Small scope | No design.md and no tasks.md; one slice | One Gemfile line and its lockfile; no architectural choice | y - follows from Q1 |

**Open questions:** none - all resolved or logged above.

## Answers

- Q1 How to fix the two image_processing advisories: "Atualizar para ~> 2.3" - criteria SCAN-01, SCAN-02; Out of Scope (removing the gem)
- Q2 What must never happen (N1 silence via ignore list, N2 app or RSpec broken): "N1 e N2 (Recommended)" - criteria SCAN-04, SCAN-05, SCAN-06; N1, N2
- Q3 How to prove "a new run on GitHub Actions ends without warnings": "Só checagem local", then replaced by Q4 and Q5 - criteria SCAN-02, SCAN-03
- Q4 How SCAN-01 to SCAN-06 are proven (checks run alone or RSpec examples named after the IDs): "deixar para eu ver no ci mesmo" - criteria SCAN-07; check C7
- Q5 Local checks plus the user seeing CI, or CI only: "Local + CI por você (Recommended)" - checks C1-C6 run locally before the commit; criteria SCAN-07 proven by check C7, the user's confirmation after the push they authorize
- Q6 image_processing 2.x no longer brings `ruby-vips`, and production boot warns about it (add ruby-vips, disable variants, or accept the warning): "Adicionar ruby-vips (Recommended)" - criteria SCAN-08; Out of Scope (adding mini_magick, libvips in Dockerfile.dev)

## User Stories

### P1: Security scan without warnings ⭐ MVP

**User Story**: As the developer of garmin_training_data, I want the Ruby security scan to pass so that a red `scan_ruby` job means a new problem, not a known one.

**Why P1**: It is the whole issue.

**Acceptance Criteria** (each line is one EARS pattern, and starts with its requirement ID):

1. **SCAN-01** The Gemfile SHALL declare `image_processing` with the requirement `~> 2.3`, and `Gemfile.lock` SHALL resolve it to version 2.3.1 or later.
2. **SCAN-02** WHEN `bin/bundler-audit check --update` runs in the `web` container THEN the system SHALL exit with status 0 and report no vulnerability.
3. **SCAN-03** WHEN `bin/brakeman --no-pager --quiet --exit-on-warn --exit-on-error` runs in the `web` container THEN the system SHALL exit with status 0.
4. **SCAN-04** The `ignore` list of `config/bundler-audit.yml` SHALL hold only the generated entry `CVE-THAT-DOES-NOT-APPLY`.
5. **SCAN-05** WHEN the RSpec suite runs in the test environment THEN the system SHALL report every example as passing, with zero failures.
6. **SCAN-06** WHEN the application boots in production mode with `SECRET_KEY_BASE` set and eager loads its code THEN the system SHALL finish with exit status 0, `image_processing` loaded.
7. **SCAN-07** WHEN the fix is pushed to `main` THEN the `scan_ruby` job of the CI workflow SHALL finish with conclusion success.
8. **SCAN-08** WHERE `libvips` is installed, WHEN the application boots in production mode THEN the system SHALL use `ActiveStorage::Transformers::Vips` as its variant transformer, with `ruby-vips` declared in the Gemfile as `~> 2.3` and `require: false`.

**Independent Test**: After `docker compose build`, `docker compose run --rm --no-deps web bin/bundler-audit check --update` prints "No vulnerabilities found" and exits 0.

---

## Sources

- https://github.com/griseduardo/garmin_training_data/issues/7 - the scope and the acceptance criteria
- https://github.com/griseduardo/garmin_training_data/actions/runs/51649404276/job/159651317297 - the reference run: step "Scan for known security vulnerabilities in gems used" failed, Brakeman step passed

## Checks

Every check but C7 is one command run alone at the repository root, judged by its exit code, with Docker running and after `docker compose build`. C7 is the user's own look at GitHub Actions, logged with their words on a Walked line once they confirm it.

**C1** - image_processing is declared as `~> 2.3` and locked at 2.3.1 or later (SCAN-01)
Proof: `grep -q '^gem "image_processing", "~> 2.3"$' Gemfile && docker compose run --rm --no-deps web ruby -rbundler -e 'spec = Bundler::LockfileParser.new(File.read("Gemfile.lock")).specs.find { |s| s.name == "image_processing" }; exit(spec && spec.version >= Gem::Version.new("2.3.1") ? 0 : 1)'`

**C2** - bundler-audit reports no vulnerability (SCAN-02)
Proof: `docker compose run --rm --no-deps web bin/bundler-audit check --update`

**C3** - Brakeman reports no warning (SCAN-03)
Proof: `docker compose run --rm --no-deps web bin/brakeman --no-pager --quiet --exit-on-warn --exit-on-error`

**C4** - The ignore list holds only the generated placeholder (SCAN-04)
Proof: `test "$(grep -cE '^\s+- ' config/bundler-audit.yml)" = 1 && grep -qx '  - CVE-THAT-DOES-NOT-APPLY' config/bundler-audit.yml`

**C5** - The RSpec suite passes (SCAN-05)
Proof: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec"`

**C6** - The app boots and eager loads in production with image_processing loaded (SCAN-06)
Proof: `docker compose run --rm --no-deps -e RAILS_ENV=production -e SECRET_KEY_BASE=check-value web bin/rails runner 'Rails.application.eager_load!; exit(defined?(ImageProcessing) ? 0 : 1)'`

**C8** - With `libvips` installed, Active Storage uses the vips transformer, and `ruby-vips` is declared `~> 2.3`, `require: false` (SCAN-08)
Proof: `grep -q '^gem "ruby-vips", "~> 2.3", require: false$' Gemfile && docker compose run --rm --no-deps --user root -e RAILS_ENV=production -e SECRET_KEY_BASE=check-value web bash -c 'apt-get update -qq && apt-get install -y -qq --no-install-recommends libvips && bin/rails runner "Rails.application.eager_load!; exit(ActiveStorage.variant_transformer == ActiveStorage::Transformers::Vips ? 0 : 1)"'`

**C7** - The `scan_ruby` job is green on GitHub Actions for the pushed fix (SCAN-07)
Proof: walk - after the push the user authorizes, the user opens the CI run of that commit and confirms `scan_ruby` finished with success

---

**Run rspec**: `docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec --format documentation"`

**Build**: `docker compose build`

## Handoff

**Walked:** 2026-12-24 - after the push of `0e16742`, run 51656371165 (job `scan_ruby` 159674640508) - user: "Está verde"
