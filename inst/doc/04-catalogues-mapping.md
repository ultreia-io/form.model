# 04 - Catalogue mapping reference

> When data moves from one information system to another, the receiving system may use different values to represent the same information.
>
> A **catalogue mapping** defines how values in the source catalogue correspond to values in the target catalogue. Applications can reuse this mapping whenever they transfer data between the two systems.

## 1 Schema validation {#schema-validation}

`form.model` checks the YAML structure, applies lookup defaults and checks that alternatives have distinct selections. Preparation then checks the named lookups, loads the required tables and checks the correspondence files.

[Download the catalogue mapping schema (YAML)](../schema/catalogues-mapping-1.0.0.yaml){download="catalogues-mapping-1.0.0.yaml"}

## 2 Mapping at a glance {#mapping-at-a-glance}

The [survey mapping](../examples/survey/mapping/catalogues-mapping.yaml) converts station IDs and observer names into the codes expected by the survey.

```yaml
schema_version: "1.0.0"
catalogues:
  source:
    configuration: source
    catalogue: code_lists
    lookup: id
  target:
    configuration: target
    catalogue: code_lists
    lookup: code
mappings:
  stations:
    source:
      table: stations
    file: correspondences/stations.csv
  observers:
    - source:
        table: observers
        property: name
      lookup: name
      property: code
    - source:
        table: observers
        lookup: name
      lookup: name
      property: code
```

## 3 File structure {#file-structure}

The mapping file declares which catalogues to use and how to obtain the values needed from each target table.

Table: Syntax of the mapping file

| Property                               | Required | Purpose                                                        |
| -------------------------------------- | -------- | -------------------------------------------------------------- |
| `schema_version`                       | Yes      | Identifies the version of the mapping format.                  |
| [`catalogues`](#select-the-catalogues) | Yes      | Selects the source and target catalogues.                      |
| [`mappings`](#declare-the-mappings)    | Yes      | Declares how to resolve values for each required target table. |

Use the string `"1.0.0"` for `schema_version`. This version is independent of the catalogue publications and the correspondence files.

## 4 Catalogue selections (`catalogues`) {#select-the-catalogues}

Declare both `source`, which identifies the incoming catalogue, and `target`, which identifies the catalogue supplying the results. Both selections use the same properties.

Table: Syntax of a catalogue selection

| Property                               | Required | Purpose                                         |
| -------------------------------------- | -------- | ----------------------------------------------- |
| [`configuration`](#configuration-name) | Yes      | Selects a configuration supplied by the caller. |
| [`catalogue`](#catalogue-name)         | Yes      | Selects a catalogue within that configuration.  |
| [`lookup`](#lookup-defaults)           | No       | Gives this side a default lookup column.        |

The survey uses the incoming configuration as `source` and the survey-code configuration as `target`. Each selects its own `code_lists` catalogue.

```yaml
catalogues:
  source:
    configuration: source
    catalogue: code_lists
    lookup: id
  target:
    configuration: target
    catalogue: code_lists
    lookup: code
```

### 4.1 Configuration name (`configuration`) {#configuration-name}

Use a name in the list of configurations supplied by the caller. The locations, credentials and lookup settings come from the [catalogue configuration and sources files](https://ultreia-io.github.io/form.model/03-catalogues.html).

In the survey, the caller supplies the incoming and target configurations under the names `source` and `target`.

### 4.2 Catalogue name (`catalogue`) {#catalogue-name}

Use a name declared under `catalogues` in the selected configuration.

Both survey selections use the name `code_lists`. Each name is resolved within its own configuration.

### 4.3 Default lookup (`lookup`) {#lookup-defaults}

Use a lookup column name as the default for this side. Each mapping needs an effective lookup on both sides, supplied either by the catalogue selection or by the mapping entry.

The survey uses `id` as the default source lookup and `code` as the default target lookup. The station mapping inherits both.

## 5 Target table mappings (`mappings`) {#declare-the-mappings}

Declare at least one target table. Each key under `mappings` is a target table ID. A single correspondence is written directly under the table ID. For several alternatives, declare a non-empty list. The same source table can supply inputs for different target tables.

Table: Syntax of a mapping entry

| Property                        | Required | Purpose                                      |
| ------------------------------- | -------- | -------------------------------------------- |
| [`source`](#source-properties)  | Yes      | Identifies where the input values come from. |
| [`lookup`](#target-lookup)      | No       | Overrides the default target lookup.         |
| [`property`](#target-property)  | No       | Chooses the target value to return.          |
| [`file`](#correspondence-files) | No       | Supplies an explicit correspondence file.    |

The survey station mapping uses one correspondence.

```yaml
mappings:
  stations:
    source:
      table: stations
    file: correspondences/stations.csv
```

### 5.1 Target lookup (`lookup`) {#target-lookup}

Use a lookup name declared for the target table to choose which column to search.

The observer mapping searches for a name using `lookup: name`.

> **Convention over configuration**
>
> You can omit the entry’s `lookup` when `catalogues.target.lookup` supplies it.

### 5.2 Returned column (`property`) {#target-property}

Use a column name from the target table to choose the value returned from a matching record.

The observer mapping searches by name and returns the observer’s code using `property: code`.

> **Convention over configuration**
>
> You can omit the entry’s `property` to return the value from the target lookup column.
>
> The station mapping inherits the target `code` lookup and returns the target row’s `code`.

### 5.3 Alternatives {#alternatives}

The source table, effective source lookup, effective target lookup and returned property identify an alternative. The caller must select one unambiguously before resolving inputs. Each mapping uses the selected alternative throughout resolution.

The survey’s observer mapping accepts either a source observer ID or a supplied name. Both alternatives return a target code.

```yaml
mappings:
  observers:
    - source:
        table: observers
        property: name
      lookup: name
      property: code
    - source:
        table: observers
        lookup: name
      lookup: name
      property: code
```

## 6 Mapping source (`source`) {#source-properties}

The source of a mapping identifies the table and column associated with incoming values. A source may also select a column from a matching record to pass to the target lookup.

Table: Syntax of `source`

| Property                       | Required | Purpose                                        |
| ------------------------------ | -------- | ---------------------------------------------- |
| [`table`](#source-table)       | Yes      | Identifies the input table.                    |
| [`lookup`](#source-lookup)     | No       | Overrides the default source lookup.           |
| [`property`](#source-property) | No       | Selects a value from a matching source record. |

### 6.1 Source table (`table`) {#source-table}

Use a table ID in the source catalogue.

The survey’s station mapping declares `table: stations`, which identifies the incoming station table.

### 6.2 Source lookup (`lookup`) {#source-lookup}

Use a lookup name declared for the source table to identify the input column. An effective source lookup is required even for a CSV correspondence or a direct mapping, where the source table’s rows are unnecessary.

The second observer alternative uses the `name` column as input.

```yaml
source:
  table: observers
  lookup: name
```

> **Convention over configuration**
>
> You can omit `source.lookup` when `catalogues.source.lookup` supplies it.

### 6.3 Source property (`property`) {#source-property}

Use a column name from the source table to read a value from the record found by the source lookup. That value is passed to the target lookup.

The first observer alternative finds the source observer by ID and reads the `name` column.

```yaml
source:
  table: observers
  property: name
```

## 7 Resolve inputs {#resolve-inputs}

Each input is resolved through the selected mapping. Choose either `source.property` or `file` when an intermediate correspondence is needed. The two properties are mutually exclusive.

Table: How a mapping obtains the value to search for

| Declaration             | Value submitted to the target lookup                                    |
| ----------------------- | ----------------------------------------------------------------------- |
| `source.property`       | The selected property from the matching source record.                  |
| `file`                  | The `target_value` from the row whose `source_value` matches the input. |
| Both properties omitted | The original input.                                                     |

Catalogue lookups check exact matches first, then catalogue aliases, then normalized names when name matching is configured. A CSV correspondence uses its own keys. If there is no correspondence for the input, the result stays unresolved. Multiple matching catalogue records remain ambiguous even when they share the returned property.

### 7.1 Match through a source property {#lookup-source-record}

Use the source lookup to find a record. Read the selected column and submit it to the target lookup. A missing or ambiguous source record prevents further resolution.

The survey maps `person-alice` by reading `Example Alice` from the source record. The target name lookup matches `Alice Example` and returns `ALICE`.

### 7.2 Match through a correspondence file {#lookup-correspondence}

Compare the input to the CSV key exactly and with case sensitivity. Pass the corresponding target value to the target lookup, which applies its own matching settings.

The survey’s CSV maps `station-north` to `001`. Its `station-legacy` row supplies `OLD-STATION`, which a target alias resolves to `001`.

### 7.3 Match the original input {#lookup-original-input}

Send the input directly to the target lookup. Only the target data is used for this match.

The second observer alternative takes `Alice Example` as input and returns the target code `ALICE`.

## 8 Correspondence files (`file`) {#correspondence-files}

The `file` property accepts a local CSV path. Relative paths start from the directory containing the mapping YAML. The CSV must have exactly two columns in the following order. Both columns must contain non-empty text.

Table: Syntax of a correspondence CSV

| Column         | Purpose                                                   |
| -------------- | --------------------------------------------------------- |
| `source_value` | Holds the incoming value used to find the correspondence. |
| `target_value` | Holds the value passed to the target lookup.              |

Leading zeros are preserved, and case matters for the incoming key. Identical pairs are deduplicated. Several source values can share a target value. Distinct target values for the same source value make that input ambiguous.

This extract from the survey CSV shows a repeated pair for `station-north` and two conflicting values for `station-conflict`.

```csv
source_value,target_value
station-north,001
station-north,001
station-south,002
station-conflict,001
station-conflict,002
```

[Download the survey correspondence CSV](../examples/survey/mapping/correspondences/stations.csv).
