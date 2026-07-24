# Compile-time feature disables

Prefer **GN args** in `config/args.gn` over invasive C++ deletions.

When a Google service has no clean GN flag:

1. Search `//chrome` and `//components` for the feature flag name.
2. Force `base::Feature` default to `FEATURE_DISABLED_BY_DEFAULT`.
3. Add a small patch under `patches/privacy/` or here.
4. Document in `docs/TRACKING_REMOVAL.md`.

Features we always try to kill (runtime + build):

| Feature | Why |
|---------|-----|
| InterestGroupStorage / Fledge | Ad auction APIs |
| BrowsingTopics | Topics API tracking |
| OptimizationHints | Google optimization guide fetch |
| Translate | Google Translate integration |
| MediaRouter / Dial | Cast discovery chatter |
| AutofillServerCommunication | Server-side autofill |
| DomainReliability | Google domain reliability uploads |
| ClientSidePhishing | Phone-home model fetch (optional; weakens phishing protection) |
