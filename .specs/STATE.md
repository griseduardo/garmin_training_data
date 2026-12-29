# State

## Decisions

### AD-001 - `.specs/` is tracked in git

**Status**: active
**Date**: 2026-12-24
**Decision**: The `.specs/` folder is versioned and committed together with the code of each slice.
**Rationale**: Asked "`.specs/` tracked in git, committed with the code?" on the backend-app spec; user: "os pontos de confirmação pode aconfirmar e aprovar a spec".

## Handoff

**Feature**: initial-docs - single slice committed (`aa8a183`); `check_proofs.py` 19 pass at `aa8a183`.
**Dispatched:** 2026-12-29 - Verifier at `aa8a183` (diff `135407c..aa8a183`) - returned PASS, no finding
