# State

## Decisions

### AD-001 - `.specs/` is tracked in git

**Status**: active
**Date**: 2026-12-24
**Decision**: The `.specs/` folder is versioned and committed together with the code of each slice.
**Rationale**: Asked "`.specs/` tracked in git, committed with the code?" on the backend-app spec; user: "os pontos de confirmação pode aconfirmar e aprovar a spec".

## Handoff

**Feature**: activities - slices S1 to S3 committed (`20c5bf9`, `ebd0486`, `9e716ed`); `check_proofs.py` 30 pass at `9e716ed`.
**Dispatched:** 2026-12-27 - Verifier at `9e716ed` (diff `69768eb..9e716ed`) - returned PASS, no finding
