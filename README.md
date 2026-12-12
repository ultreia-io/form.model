# form.model

[![Build](https://img.shields.io/github/actions/workflow/status/ultreia-io/form.model/Build.yaml?branch=develop&label=Build&logo=githubactions&logoColor=white)](https://github.com/ultreia-io/form.model/actions/workflows/Build.yaml?query=branch%3Adevelop)
[![Website](https://img.shields.io/badge/website-documentation-blue?logo=readthedocs&logoColor=white)](https://ultreia-io.github.io/form.model/index.html)
[![License](https://img.shields.io/badge/license-LGPL--2.1-blue?logo=gnu&logoColor=white)](https://github.com/ultreia-io/form.model/blob/main/LICENSE)

[![Latest release](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fapi.github.com%2Frepos%2Fultreia-io%2Fform.model%2Freleases%2Flatest&query=%24.tag_name&label=Latest%20release&color=blue&logo=github&logoColor=white)](https://github.com/ultreia-io/form.model/releases/latest)
[![CRAN release](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fcrandb.r-pkg.org%2Fform.model&query=%24.Version&label=CRAN%20release&color=brightgreen&logo=r&logoColor=white)](https://CRAN.R-project.org/package=form.model)

[![Coverage develop](https://img.shields.io/codecov/c/github/ultreia-io/form.model/develop?label=coverage%20develop&logo=codecov)](https://app.codecov.io/gh/ultreia-io/form.model/tree/develop)
[![Coverage main](https://img.shields.io/codecov/c/github/ultreia-io/form.model/main?label=coverage%20main&logo=codecov)](https://app.codecov.io/gh/ultreia-io/form.model/tree/main)

## About this project

> `form.model` gives R packages a shared way to describe data structures, such as Excel worksheets and database tables, and link their fields to reference catalogues.

Read the [Terminology](https://ultreia-io.github.io/form.model/01-terminology.html) for the concepts used throughout this documentation.

## Forms

A **form model** is a versioned YAML definition. A `workbook` model describes an Excel workbook. A `tabular` model describes data arranged in tables, such as a database extract or a set of CSV files.

Both kinds describe the following.

- The sheets and the fields they contain.
- Field types, required values and constraints.
- The keys that identify records and link related sheets.
- The catalogue lookups used by individual fields.
- The layout of each sheet, including fixed cell addresses or the first data row and the order of columns.

The package checks these definitions and exposes them through a common R API. Applications can load a local model and select it by its identity and version.

For example, an exporter can use a `tabular` model for the tables it reads from a database and a `workbook` model for the Excel file it writes.

The guides use an Excel survey workbook for their examples.

Explore the [form model specification](https://ultreia-io.github.io/form.model/02-form-model.html).

## Catalogues

A **catalogue** is a named collection of tables used to look up codes or records.

The configuration file names the tables and defines how each lookup matches values. The sources file specifies where to retrieve the catalogues and how to connect to them. The cache keeps verified downloads for the next time you prepare catalogues.

To reuse the same records, aliases and lookup settings across runs, save the prepared catalogues in an RDS file. An application can read that file in a new R session without contacting the sources or accessing the cache.

Explore the [catalogue specification](https://ultreia-io.github.io/form.model/03-catalogues.html).

## Mapping

A **mapping** defines how to translate values from a source catalogue into values in a target catalogue.

A mapping can follow an explicit correspondence, match records through a shared property or look up the original value directly in the target catalogue.

Explore the [catalogue mapping specification](https://ultreia-io.github.io/form.model/04-catalogues-mapping.html).

## Design principles

- **Model-driven architecture** — Tools use shared YAML definitions to describe data structures, lookups and mappings.
- **Convention over configuration** — Default values and shorthand keep YAML definitions concise.
- **Schema validation** — Versioned schemas define which properties are required and which values they accept. Diagnostics point to invalid declarations.

## Install and use

Install `form.model` from CRAN when the release is available there.

```r
install.packages("form.model")
```

To install from GitHub, use `pak`. Install it first if you don’t already have it.

```r
install.packages("pak")
```

To install the latest release from GitHub, use this command.

```r
pak::pkg_install("ultreia-io/form.model@*release")
```

To try the development version, use the `develop` branch.

```r
pak::pkg_install("ultreia-io/form.model@develop")
```

Load `form.model` at the start of each R session where you use it.

```r
library(form.model)
```

## Documentation

### Reference

- [Terminology](https://ultreia-io.github.io/form.model/01-terminology.html) — definitions used across the package and its guides.
- YAML specifications for [form models](https://ultreia-io.github.io/form.model/02-form-model.html), [catalogues](https://ultreia-io.github.io/form.model/03-catalogues.html) and [catalogue mappings](https://ultreia-io.github.io/form.model/04-catalogues-mapping.html).
- [R API reference](https://ultreia-io.github.io/form.model/reference/index.html) — functions, arguments and return values.
- [Example files and schemas](https://ultreia-io.github.io/form.model/05-example-files-and-schemas.html) — download the survey workbook, YAML definitions and schemas.

### Guides

- [01 - Use a form model](https://ultreia-io.github.io/form.model/articles/guide-01-use-form-model.html) — load the survey model and find a sheet and a field.
- [02 - Use catalogues with a form](https://ultreia-io.github.io/form.model/articles/guide-02-use-catalogues.html) — search the survey catalogues and configure remote sources.
- [03 - Use catalogue mappings](https://ultreia-io.github.io/form.model/articles/guide-03-use-catalogue-mappings.html) — translate values between the two survey catalogues.
- [04 - Create a form model](https://ultreia-io.github.io/form.model/articles/guide-04-create-form-model.html) — write and check a model for your own workbook.
- [05 - Create a catalogue](https://ultreia-io.github.io/form.model/articles/guide-05-create-catalogue.html) — generate a catalogue from your CSV tables and read it back.

### For developers

- [Contributing](https://ultreia-io.github.io/form.model/CONTRIBUTING.html) — prepare and submit a change.
- [Maintainer guide](https://ultreia-io.github.io/form.model/DEVELOPMENT.html) — run local checks and prepare a release.
- [CI workflows](https://ultreia-io.github.io/form.model/CI.html) — follow the platform checks, site deployment and release workflows.

## Related packages

- [form.validation](https://github.com/ultreia-io/form.validation) validates submitted data against form models and references.
- [form.tools](https://github.com/ultreia-io/form.tools) splits forms using form model layouts and keys.
