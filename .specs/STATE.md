# State

## Decisions

### AD-001 - `.specs/` is tracked in git

**Status**: active
**Date**: 2026-12-24
**Decision**: The `.specs/` folder is versioned and committed together with the code of each slice.
**Rationale**: Asked "`.specs/` tracked in git, committed with the code?" on the backend-app spec; user: "os pontos de confirmação pode aconfirmar e aprovar a spec".

## Handoff

**Feature**: refactoring-part-1 - slices S1 (`88a9a61`) and S2 (`49e7bfd`) committed; `check_proofs.py` 19 pass at `49e7bfd`.
**Dispatched:** 2026-12-28 - Verifier at `49e7bfd` (diff `47d3367..49e7bfd`) - returned PASS, no finding
