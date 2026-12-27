# State

## Decisions

### AD-001 - `.specs/` is tracked in git

**Status**: active
**Date**: 2026-12-24
**Decision**: The `.specs/` folder is versioned and committed together with the code of each slice.
**Rationale**: Asked "`.specs/` tracked in git, committed with the code?" on the backend-app spec; user: "os pontos de confirmação pode aconfirmar e aprovar a spec".

## Handoff

**Feature**: startup-sync - slices S1 to S3 committed (`d823fce`, `fd05748`, `dbda46a`); `check_proofs.py` 32 pass at `dbda46a`.
**Dispatched:** 2026-12-27 - Verifier at `dbda46a` (diff `a80456c..dbda46a`) - returned PASS, no finding
