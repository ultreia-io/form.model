## Check results

`R CMD check --as-cran` for form.model 0.7.0 passed in these environments.

* Local computer — Linux Mint 22.3, R 4.6.2.
* GitHub Actions — Ubuntu, R 4.6.2.
* GitHub Actions — Ubuntu, R-devel (2026-11-28, r91005).
* GitHub Actions — macOS, R 4.6.2.
* GitHub Actions — Windows, R 4.6.2 (UCRT).

All checks reported 0 errors, 0 warnings and 0 notes.

## Release summary

This update brings the reference catalogue and mapping functionality from form.references into form.model. The new CRAN imports support HTTP catalogue retrieval (curl), SHA-256 verification (digest) and HTTP Basic authentication (base64enc).

Consumers can use a single package to load form models, retrieve reference tables and map values between catalogues.
