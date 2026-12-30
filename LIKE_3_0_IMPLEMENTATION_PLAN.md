# LIKE 3.0 Incremental Implementation Plan

Branch: like-3.0-foundation

This plan limits each milestone to one independently testable behavior change.
No milestone should modify main directly.

## Milestone 1 - Foundation

- Freeze the 2.x behavior at the audited commit.
- Record baseline analyzer, test, coverage and platform results.
- Add regression-test locations without changing production behavior.
- Establish a required test gate for each subsequent milestone.

## Milestone 2 - Offline queue reliability (implemented; verification pending)

- Keep queue storage available when response caching is disabled.
- Ensure eligible mutations are durably written before returning a queued result.
- Preserve the complete absolute URL, query parameters and operation identity.
- Add queue diagnostics for disabled storage, anonymous authenticated requests and
  persistence failures.
- Add restart, retry, idempotency and account-isolation tests.

## Milestone 3 - Cache correctness (cache slice implemented and verified)

- Separate L1 memory and L2 persistent-cache policies.
- Enforce explicit network and cache policies.
- Include representation headers and session/account scope in cache identity.
- Prevent cancelled, disabled or no-store requests from populating cache.
- Add API cache byte budget, LRU eviction, and hit/miss/write/eviction metrics.
- Eagerly remove expired L2 entries on read.
- Verify TTL and deterministic LRU behavior in regression tests.

Verification: Flutter analyze passed; `test/regressions/offline_cache_hardening_test.dart` passed 14/14 in Colab.
Scope note: cache policy, TTL, size budget, LRU, and stats are covered. Broader cache benchmarks and API/docs review remain before release.

## Milestone 4 - Authentication boundaries (completed; merged)

- Add an explicit application-managed mode that leaves credential injection and
  401 refresh/logout handling to application interceptors.
- Keep managed authentication as the compatibility default.
- Preserve custom interceptors through client construction and `copyWith`.
- Restrict managed Authorization/API-key forwarding to the base origin and
  explicitly trusted origins; strip credentials from untrusted origins.
- Guard refresh retries against a session/account switch.

Verification: PR #36 merged into `main` as
`8c7bb40885904250f7c01d6a13cf367ffe1a2136`. Flutter analyzer passed;
`test/interceptors/like_auth_retry_interceptor_test.dart` passed 10/10 in Colab.
Coverage includes application-managed ownership, trusted-origin forwarding and
stripping, interceptor preservation through `copyWith`, concurrent refresh
coalescing, and a session switch during refresh.

## Milestone 5 - Modular profiles (in progress)

- Extract like_core.
- Build the three app-facing tiers: like_lite, like_basic, and the full like package.
- Keep optional dependencies out of lower profiles.
- Measure release size and performance for each profile.

## Release gate

For every milestone:

1. Implement only that milestone.
2. Run formatting, analyzer and regression tests.
3. Run relevant integration and benchmark tests.
4. Review the diff for API and behavior changes.
5. Commit to the milestone branch.

The next milestone must not start until the current milestone has a passing
test gate and an explicit review.
