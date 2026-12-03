# Maintainer guide

`develop` is the integration branch. `main` contains releases. Implementation branches use `feature/`.

## Code organization

The files organize functions in one package namespace. You do not source each file separately.

Each public API file contains its functions and their documentation. The matching
`-internal.R` file groups private helpers by concern.

| File                    | Responsibility                                                         |
|-------------------------|------------------------------------------------------------------------|
| `arguments.R`           | Check string arguments shared by form models, catalogues and mappings. |
| `model.R`               | Load, check and inspect form models and check field types.              |
| `model-internal.R`      | Parse YAML, check schemas and model consistency, and decode layouts.    |
| `catalogues.R`          | Read catalogue configurations, retrieve tables and prepare lookups.    |
| `catalogues-internal.R` | Check configurations and handle retrieval, caching and indexing.       |
| `mapping.R`             | Read mappings, prepare catalogues and resolve correspondences.          |
| `mapping-internal.R`    | Check mappings and read correspondence files.                           |
| `form.model-package.R`  | Provide package-level documentation.                                   |

Loading follows this call sequence:

```text
read_form_model()
  +-- resolve_package_resource_path()       Resolve the path when package is supplied
  +-- read_yaml_data()
  |     +-- yaml_profile()  Reject excluded YAML constructs
  |     +-- yaml::yaml.load() Parse data without evaluating expressions
  +-- as_form_model()
        +-- check_form_model()
              +-- read_form_schema()    Load the package-owned structural schema
              +-- schema_check()   Check properties and value types
              +-- semantic_check() Check references and consistency
```

Model definitions are checked in two steps:

1. **Structure:** required properties and their types, such as a field's `type`.
2. **Consistency:** valid combinations, such as unique cell locations and `minimum <= maximum`.

Consistency checks run only when structure passes.

`check_form_model()` returns diagnostics. `read_form_model()` and `as_form_model()` reject invalid definitions.

## Local verification

Run from the package root with development dependencies and LaTeX installed:

```sh
Rscript tools/check.R
```

This generates documentation, runs tests, builds and checks the archive with `--as-cran`, then builds the website.

Local and CI checks share the CRAN mirror settings in `tools/check.Renviron`. All CRAN checks remain enabled.

Pushes to `develop` and `feature/` branches run **Build** on Linux with the release version of R.
After the checks pass, Build measures coverage with `covr` and uploads it to Codecov.

Run **Actions → Check All Platforms** to check Linux with R release and R-devel, macOS, and Windows on demand.

The README coverage badges link to the Codecov report.

Archives and check output stay in `build/`.

`roxygen2`, `rcmdcheck`, and `pkgload` are development tools, not runtime dependencies.

Review coverage gaps for missing behaviour. Check installed resources, runnable examples, and website navigation.

Keep the versioned model, reference and mapping schemas authoritative. Semantic invariants live in R and must have focused behavioural tests.

If you want to update the survey catalogue data, see the instructions in `inst/examples/survey/README.md`.
The site build publishes the packaged schemas and examples as downloads.

## GitHub Release

1. **Prepare the release on `develop`:**

   1. **Prepare the release files:** update the version in `DESCRIPTION`, finalize `NEWS.md`, `cran-comments.md` and documentation.
   2. **Perform the [local checks](#local-verification).**
   3. **Commit the changes:** use `[form.model] Release <version>`.
   4. **Push the release commit.**

2. **Start the release on GitHub:**

   1. Open **Actions → Start Release**.
   2. Click **Run workflow**, select `develop`, then click **Run workflow** to confirm.
   3. Wait for Start Release to check all four environments, save the checked Linux archive and open the release PR.

3. **Merge the release PR:**

   1. Review the release PR and click **Merge pull request**, then **Confirm merge**.
   2. Merging automatically starts the **Publish Release** workflow.

**Publish Release** verifies that the merged files match the checked commit. It publishes the checked
Linux archive and its checksum on GitHub and deploys the documentation.
Set the repository Actions variable `SUBMIT_TO_CRAN` to `true` to submit the same archive to CRAN.

## Manual CRAN submission

Use this fallback only if the release has not already been submitted by CI.

Start from a clean working tree. Replace `version` with the release version to submit.

```sh
# Fetch the published release tags.
git fetch origin --tags
# Check out the release tag.
git switch --detach version
```

Run these commands in R from the package root, with `devtools` installed.

```r
# Build and run R CMD check --as-cran, including the PDF manual and incoming checks.
devtools::check(args = "--as-cran", manual = TRUE, remote = TRUE, error_on = "warning")

# After resolving errors and warnings and reviewing NOTES, submit the release to CRAN.
devtools::submit_cran()
```

This manual route rebuilds from the release tag. CI submits the existing GitHub archive unchanged.

Confirm CRAN's email, then wait for its checks and response.

## License

LGPL-2.1. See [LICENSE](LICENSE).
