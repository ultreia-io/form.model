# 03 - Catalogue reference

> A catalogue is a collection of tables that provide a shared source of reference data.
>
> One use of a catalogue is to connect a value in a form to a shared reference record.
>
> - **Validation** checks whether a submitted value matches a reference record.
> - **Import** uses the match to link incoming data to an existing record.
> - **Export** retrieves the reference value to write to the output.
>
> Maintaining reference data in a catalogue lets you update it in one place. Several forms, applications or information systems can then use the same reference data.
>
> A form can use several catalogues at once, even when they come from different sources. You can define the whole set together.

To define a set of catalogues, use two YAML files:

- The configuration file identifies the tables the application needs and describes how to search them (`catalogues-configuration.yaml`).
- The sources file specifies where to retrieve each catalogue (`catalogues-sources.yaml`).

## 1 Schema validation {#schema-validation}

We use a schema to validate each YAML file. The schemas define the required properties and the values they accept. When `form.model` loads the files, it checks their declarations and reports where an invalid entry appears.

- [Download the catalogue configuration schema (YAML)](../schema/catalogues-configuration-1.0.0.yaml){download="catalogues-configuration-1.0.0.yaml"}
- [Download the catalogue sources schema (YAML)](../schema/catalogues-sources-1.0.0.yaml){download="catalogues-sources-1.0.0.yaml"}

## 2 Catalogues at a glance {#catalogues-at-a-glance}

This reduced example uses two tables from the [packaged survey configuration](../examples/survey/catalogues/target/catalogues-configuration.yaml).

```yaml
schema_version: "1.0.0"
catalogues:
  code_lists:
    label: Code lists
    tables:
      stations:
        code:
          matching: exact
          ignore_case: false
  registries:
    label: Registries
    tables:
      contacts:
        name:
          matching: name
        email: {}
```

The [survey sources file](../examples/survey/catalogues/target/catalogues-sources.yaml) uses the same catalogue names.

```yaml
schema_version: "1.0.0"
catalogues:
  code_lists:
    url: code_lists/
  registries:
    url: registries/
```

## 3 File structure {#file-structure}

Both files begin with the same two properties. The catalogue names connect their entries across the two files.

Table: Syntax of the catalogue files

| Property                    | Required | Purpose                                                        |
| --------------------------- | -------- | -------------------------------------------------------------- |
| `schema_version`            | Yes      | Identifies the schema version of the YAML file.                |
| [`catalogues`](#catalogues) | Yes      | Maps catalogue names to lookup definitions or source settings. |

The supported value for `schema_version` is the string `"1.0.0"` in both files.

Each `catalogues` entry is named, and the mapping requires at least one entry. Every name in the sources file must also appear in the configuration. To retrieve a catalogue, declare a source for its name.

## 4 Catalogue configuration ([`catalogues`]{#catalogues}) {#catalogue-configuration}

A configuration entry names the tables in a catalogue and the columns used for lookups.

Table: Syntax of a catalogue entry

| Property                      | Required | Purpose                                     |
| ----------------------------- | -------- | ------------------------------------------- |
| [`label`](#catalogue-label)   | No       | Gives the catalogue a display name.         |
| [`tables`](#catalogue-tables) | Yes      | Maps table IDs to their lookup definitions. |

### 4.1 Label (`label`) {#catalogue-label}

A label is a non-empty text value used as the display name for a catalogue.

The survey gives `code_lists` this label.

```yaml
catalogues:
  code_lists:
    label: Code lists
```

> **Convention over configuration**
>
> You can omit `label` to use the catalogue name as its label.

### 4.2 Tables (`tables`) {#catalogue-tables}

Use the IDs declared by the catalogue. Specify at least one table and give each table one or more lookups, keyed by their actual column names.

In the survey, `contacts` has lookups on both the `name` and `email` columns.

```yaml
tables:
  contacts:
    name:
      matching: name
    email: {}
```

## 5 Lookups {#lookups}

A lookup defines how to search one column of a catalogue table.

Table: Syntax of a lookup

| Property                             | Required | Purpose                                                |
| ------------------------------------ | -------- | ------------------------------------------------------ |
| [`matching`](#lookup-matching)       | No       | Selects how a lookup compares text.                    |
| [`ignore_case`](#lookup-ignore-case) | No       | Controls whether uppercase and lowercase are distinct. |

### 5.1 Matching (`matching`) {#lookup-matching}

There are two types of matching.

- `exact` compares whole values.
- `name` allows a normalized-name match and can find a record when its words appear in a different order.

The survey’s contact name lookup uses `name`. Searching for `Example Alice` can find `Alice Example`.

```yaml
tables:
  contacts:
    name:
      matching: name
```

> **Convention over configuration**
>
> The default is `exact`. You can omit `matching` to use it.

### 5.2 Case matching (`ignore_case`) {#lookup-ignore-case}

`ignore_case` controls how both matching modes compare letter case.

- `true` treats uppercase and lowercase letters as equivalent.
- `false` requires matching letter case.

The survey’s station code lookup requires matching case. Searching for `ST01` finds that station. Searching for `st01` yields no match.

```yaml
tables:
  stations:
    code:
      ignore_case: false
```

> **Convention over configuration**
>
> The default is `true`. You can omit `ignore_case` to use it.
>
> In the survey, `email: {}` uses both defaults, and the contact name lookup overrides only `matching`.

When a table needs just one lookup, you can write the column name directly after the table ID to use both defaults.

For example, this declaration looks up region codes using exact, case-insensitive comparison.

```yaml
tables:
  regions: code
```

## 6 Catalogue aliases {#catalogue-aliases}

A catalogue can provide an optional CSV of aliases so that a lookup can accept an alternative spelling or an older code and return the existing record.

Table: Syntax of the alias CSV

| Column      | Purpose                                              |
| ----------- | ---------------------------------------------------- |
| `table`     | Identifies the table in the catalogue manifest.       |
| `column`    | Names the column used by the lookup.                 |
| `alias`     | Gives the alternative value the lookup accepts.      |
| `canonical` | Gives the existing value in that column.             |

Use the four columns in this order. Each value must be non-empty, and each combination of table, column and alias must appear only once.

For example, the [survey’s alias CSV](../examples/survey/catalogues/target/code_lists/catalogue_aliases.csv) lets the lookup on `stations.code` find station `001` when the input is `OLD-STATION`.

```csv
table,column,alias,canonical
stations,code,OLD-STATION,001
```

The CSV manifest lists the alias file under the reserved ID `_aliases_` in the `catalogue` domain. The `csv_path` column identifies the file and `sha256` records the checksum verified when it is loaded.

For example, the [survey’s CSV manifest](../examples/survey/catalogues/target/code_lists/catalogue.csv) contains this entry.

```csv
domain,id,csv_path,version,updated_at,published_at,sha256
catalogue,_aliases_,catalogue_aliases.csv,1.0.0,2026-11-12,2026-11-12T07:54:03Z,04508d79bf587059d1cf52019cca783bbba034206efd7343609110d0a34c1fe7
```

When you pass an alias CSV to `create_catalogue()` through `aliases_path`, the function adds this entry and computes the checksum automatically.

## 7 Catalogue sources {#catalogue-sources}

A source tells the reader where to retrieve a catalogue and which pair of manifest files to use.

Table: Syntax of a source entry

| Property                                         | Required | Purpose                                                       |
| ------------------------------------------------ | -------- | ------------------------------------------------------------- |
| [`url`](#source-url)                             | Yes      | Locates the catalogue.                                        |
| [`manifest_basename`](#source-manifest-basename) | No       | Selects the common name of the two manifest files.            |
| [`cache`](#source-cache)                         | No       | Sets where retrieved catalogue files can be reused locally.   |
| [`user`](#source-authentication)                 | No       | Identifies the account for a private catalogue.               |
| [`password`](#source-password)                   | No       | Supplies the password for that account.                       |
| [`timeout`](#source-download-settings)           | No       | Sets the request timeout in seconds.                          |
| [`max_connections`](#source-max-connections)     | No       | Limits the number of CSV downloads that can run concurrently. |

Use `!env NAME` for any string setting in this table (`url`, `manifest_basename`, `cache`, `user` or `password`). When reading the sources file, R looks for the value in this order:

1. Use the environment variable if it contains a nonempty value.
2. Reuse a value previously entered for the same name in this R session, even across different fields or sources.
3. With `prompt = TRUE`, askpass displays `Value for NAME` and masks the input. With `prompt = FALSE` (the default), a missing value raises an error.

Use distinct variable names for sources that need different credentials. Prompted values stay in memory until R closes. Reading prepared catalogues from an RDS file requires no registry password.

### 7.1 Location (`url`) {#source-url}

Use an HTTP(S) base URL for a hosted catalogue or a directory path for a local catalogue. Relative paths start from the directory containing `catalogues-sources.yaml`.

The survey locates the local code-list catalogue next to its sources file.

```yaml
catalogues:
  code_lists:
    url: code_lists/
```

### 7.2 Manifest name (`manifest_basename`) {#source-manifest-basename}

Set the common name of the YAML and CSV manifest files, without their extensions.
Use letters, digits, underscores and hyphens, starting with a letter or digit.

This source loads `survey-catalogue.yaml` and `survey-catalogue.csv` from the same base URL.
Entries in the CSV still give data file paths relative to that URL.

```yaml
catalogues:
  code_lists:
    url: https://catalogues.example.org/
    manifest_basename: survey-catalogue
```

> **Convention over configuration**
>
> Omit `manifest_basename` to load `catalogue.yaml` and `catalogue.csv`.

### 7.3 Cache (`cache`) {#source-cache}

Set a local cache path to reuse retrieved files across R sessions. A relative cache path starts from the directory containing `catalogues-sources.yaml`. Each combination of source URL and manifest name has its own cache subdirectory.

For example, this source saves retrieved files under `cache/code_lists/`.

```yaml
catalogues:
  code_lists:
    url: code_lists/
    cache: cache/code_lists/
```

> **Convention over configuration**
>
> You can omit `cache` to use a temporary directory for the current R session.

### 7.4 Account (`user`) {#source-authentication}

Use a non-empty username for an authenticated HTTPS source. Supply `user` and `password` together.

This example declares a private registry and names the environment variable used for its password.

```yaml
catalogues:
  registries:
    url: https://catalogues.example.org/registries/
    user: registry-reader
    password: !env REGISTRY_PASSWORD
```

### 7.5 Password (`password`) {#source-password}

Use a non-empty string or an environment reference.

The example above reads the password from `REGISTRY_PASSWORD` using the resolution order described under [Catalogue sources](#catalogue-sources).

### 7.6 Request timeout (`timeout`) {#source-download-settings}

Set a positive number of seconds for each request.

For example, this source allows 90 seconds per request and limits CSV downloads to two at a time.

```yaml
catalogues:
  code_lists:
    url: https://catalogues.example.org/code_lists/
    timeout: 90
    max_connections: 2
```

> **Convention over configuration**
>
> You can omit `timeout` to use 60 seconds.

### 7.7 Concurrent downloads (`max_connections`) {#source-max-connections}

Set an integer of at least `1` to limit how many CSV downloads can run at once.

> **Convention over configuration**
>
> You can omit `max_connections` to allow up to four concurrent CSV downloads.

## 8 Saved catalogues {#saved-catalogues}

Prepare the lookups required by one or more models with `prepare_form_catalogues()`. The cache keeps verified downloads for future preparations. To reuse a particular set of records, aliases and lookup settings, save the prepared object with `write_catalogues()`. Reading that RDS file requires only `readRDS()`. Its `created_at` attribute records when the file was written, in UTC.
