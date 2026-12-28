# State

## Decisions

### AD-001 - `.specs/` is tracked in git

**Status**: active
**Date**: 2026-12-24
**Decision**: The `.specs/` folder is versioned and committed together with the code of each slice.
**Rationale**: Asked "`.specs/` tracked in git, committed with the code?" on the backend-app spec; user: "os pontos de confirmação pode aconfirmar e aprovar a spec".

## Handoff

**Feature**: activities-listing - slices S1 (`6b02ab7`) and S2 (`963813a`) committed; `check_proofs.py` 15 pass at `963813a`.
**Dispatched:** 2026-12-28 - Verifier at `963813a` (diff `6376627..963813a`) - returned PASS, no finding
