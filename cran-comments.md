## Check results

`R CMD check --as-cran` for form.model 0.9.0 completed with 0 errors, 0 warnings and 1 note in each environment.

* Local computer — Linux Mint 22.3, R 4.6.2.
* GitHub Actions — Ubuntu, R 4.6.2.
* GitHub Actions — Ubuntu, R-devel (2026-12-02, r91021).
* GitHub Actions — macOS, R 4.6.2.
* GitHub Actions — Windows, R 4.6.2 (UCRT).

The CRAN incoming note reports that the previous CRAN update was four days earlier.

## Release summary

Changes since the last CRAN release (0.7.0)

* Separate catalogue definitions and sources into two YAML files. Save data and lookup settings in portable snapshots.
* Rename model and catalogue functions.
* Infer required catalogue tables, parent key fields and fixed-cell worksheet dimensions from the model.
* Support single-column lookup shorthand with exact, case-insensitive matching by default.
