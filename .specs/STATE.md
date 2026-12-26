# State

## Decisions

### AD-001 - `.specs/` is tracked in git

**Status**: active
**Date**: 2026-12-24
**Decision**: The `.specs/` folder is versioned and committed together with the code of each slice.
**Rationale**: Asked "`.specs/` tracked in git, committed with the code?" on the backend-app spec; user: "os pontos de confirmação pode aconfirmar e aprovar a spec".

## Handoff

**Feature**: activity-types - slices S1 to S3 committed (`74f45a1`, `cb14829`, `3f498ff`), C1 proof fixed in `5ecdf42`; `check_proofs.py` 30 pass at `5ecdf42`.
**Dispatched:** 2026-12-26 - Verifier at `5ecdf42` (diff `d175472..5ecdf42`) - returned FAIL, 1 finding, closed by `cb2b4b8`; `check_proofs.py` 30 pass at `cb2b4b8`
