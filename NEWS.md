# form.model 0.14.0

* Set `severity` on `pattern`, `enum`, `sequence` and the four field bounds.
* Constraint violations are errors by default.

# form.model 0.13.0

* Set a lower bound from another field with `minimum_field`.
* Set `exclusive: true` on any of the four bounds to exclude equality. Bounds remain inclusive by default.
* Pass an alias CSV to `create_catalogue()` with `aliases_path` to register it with its checksum.
* Install `askpass` with the package for interactive catalogue authentication.
* Reuse the checked source package across platform checks, site deployment and releases.

# form.model 0.12.0

* Create a catalogue from a CSV table inventory with `create_catalogue()`.
* Read and write named catalogue manifests with `manifest_basename`.
* Prepare catalogues for one or more form models with `prepare_form_catalogues()`.
* Replace directory snapshots with prepared RDS files using `write_catalogues()`.
* Keep resolved lookup settings when preparing catalogues from another source.
* Find matching records with `find_catalogue_records()`.

# form.model 0.11.0

* Prompt for missing `!env` values in catalogue sources when `prompt = TRUE`.
* Reuse entered values by variable name within the R session. Environment variables take precedence.

# form.model 0.10.0

* Require a model kind: `workbook` or `tabular`.
* Require at least one field per sheet.
* Derive sheet dimensions from field declarations.
* Support case-sensitive text enumerations.
* Restrict catalogue bindings to `string` and `email` fields.
* Require matching field types for `maximum_field`.
* Save catalogue snapshots for one or more models with `write_form_catalogue_snapshot()`.
* Rename the form and mapping schemas to `form-model-1.0.0.yaml` and `catalogues-mapping-1.0.0.yaml`.
* Add three YAML specifications and four practical guides.

# form.model 0.9.0

* Derive required catalogue tables from field bindings. Remove the top-level `references` section from form models.
* Infer parent key fields from the parent sheet’s primary key when `parent_key.fields` is omitted.
* Derive fixed-cell worksheet dimensions from field addresses and expose the required dimensions through `get_minimum_sheet_dimensions()`.
* Allow single-column catalogue shorthand and default to exact, case-insensitive matching. Snapshots save the effective lookup settings.

# form.model 0.8.0

* Separate catalogue definitions and sources into two YAML files. Save both in portable snapshots that preserve relative CSV paths and verify file checksums.
* Rename model accessors and catalogue functions. Add shared helpers for argument checks and file checksums.
* Update the survey examples and catalogue guides. Publish only public help on the website.
* Make CRAN submission optional in the GitHub release workflow.

# form.model 0.7.0

* Merge `form.references` into `form.model`, adding catalogue retrieval, text lookups and mappings.
* Streamline CI with one Linux check on development pushes, full checks before releases and one checked archive for GitHub and CRAN.

# form.model 0.6.2

* Fix README documentation links in the source package while keeping website links relative.
* Check Linux R-devel before release and cache CI toolchains and dependencies.

# form.model 0.6.1

* Submit the checked GitHub release archive to CRAN automatically, with duplicate submission protection.
* Publish build coverage to Codecov for develop and main; remove the custom coverage report and website dependencies.
* Refresh release badges and document full local CRAN checks and manual submission.

# form.model 0.6.0

* Replace catalogue-specific reference declarations with catalogue, table and lookup bindings.
* Support optional keys and require at least one value across selected fields in a row.
* Add terminology and revised guides, with CRAN as the default installation method.
* Enable CRAN checks in CI and adapt documentation links for package installation and website use.

# form.model 0.5.1

* Enrich the survey model and include populated and empty matching workbooks.

# form.model 0.5.0

* Declare parent keys linking rows between sheets.
* Define ordered sequences within row groups.
* Use another field as a numeric upper limit with `maximum_field`.

# form.model 0.4.0

* Declare and inspect primary keys for table sheets.
* Group code lists and registry tables under form references, with a column selected by each registry field.
* Fix README documentation links and clarify the package description for CRAN checks.

# form.model 0.3.1

* Include R documentation in Git tags for direct source installation.
* Add a README badge showing the published test coverage percentage.
* Improve the website footer with company, copyright and license links.
* Use the latest R container in Linux CI and improve website dependency caching.
* Prepare for CRAN submission with a working maintainer email and the packaged vignette index.

# form.model 0.3.0

* Fix CI and release automation, including coverage uploads and documentation deployment.

# form.model 0.2.0

* Rename the package from `model.form` to `form.model`; update installation references and namespace calls.
* Derive table column counts from the ordered field definitions; remove redundant `layout.column_count` declarations.
* Simplify installation instructions and guide navigation; maintain the README directly in Markdown.
* Introduce release pull requests with manual merging, followed by package and documentation publication.

# model.form 0.1.0

* Load versioned YAML form definitions and check them against schema 1.0.0 and semantic constraints.
* Inspect ordered sheets, fields, cell and table layouts, and reference requirements.
* Support string, email, integer, number, boolean, latitude, longitude, date, and datetime fields.
* Define mandatory and conditional fields, enums, bounds, patterns, uniqueness, and code-list references.
* Expose shared field type checks for downstream validation packages.
* Include a complete survey example and guides for model authors and downstream packages.
