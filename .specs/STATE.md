# State

## Decisions

### AD-001 - `.specs/` is tracked in git

**Status**: active
**Date**: 2026-12-24
**Decision**: The `.specs/` folder is versioned and committed together with the code of each slice.
**Rationale**: Asked "`.specs/` tracked in git, committed with the code?" on the backend-app spec; user: "os pontos de confirmação pode aconfirmar e aprovar a spec".

## Handoff

**Feature**: garmin-authentication - slices S1 to S3 committed (`e5c65c7`, `52fd1ea`, `f3a656f`); `check_proofs.py` 28 pass at `f3a656f`.
**Dispatched:** 2026-12-24 - Verifier at `f3a656f` (diff `5182d81..f3a656f`) - returned PASS, no finding
