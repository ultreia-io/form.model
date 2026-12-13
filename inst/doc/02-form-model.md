# 02 - Form model reference

> A form model describes the data a workbook or a set of tables should contain. It identifies the sheets and fields, defines the values they accept and describes how records relate to each other.
>
> A form model gives the applications that read, write or check data in an information system a common description of how that data is organised and what it must contain.
>
> A form model can use one or more catalogues. This connects it to external sources of reference data that can be maintained separately from the model. See the [catalogue reference](https://ultreia-io.github.io/form.model/03-catalogues.html).
>
> Applications can share the same YAML definition. A validator can generate checks from it, and an exporter can use it to locate the cells and columns to fill in a workbook.

## 1 Schema validation {#schema-validation}

`form.model` checks the YAML structure against its schema, then checks that declarations agree with one another. A diagnostic identifies the location of an invalid declaration.

[Download the form model schema (YAML)](../schema/form-model-1.0.0.yaml){download="form-model-1.0.0.yaml"}

## 2 YAML conventions {#yaml-conventions}

Use one UTF-8 document with unique string keys. Unknown properties are invalid. Form model YAML excludes tags, anchors, aliases, merges, directives and document markers.

Identifiers start with an ASCII letter, followed by letters, digits, dots, underscores or hyphens. Full field IDs combine the sheet and field names.

For example, `Observations.observation_id` identifies `observation_id` in `Observations`.

Quote versions, numeric-looking codes and text codes.

For example, quote `"yes"`, `"no"`, `"on"` and `"off"`.

Use `true` and `false` for booleans. An empty YAML value, `null` or `~` denotes null. Write `""` for an empty string. Omit unused optional properties.

YAML lets you write the same mapping on separate lines or inline in braces.

These two examples declare the same `count` field from `Observations`.

```yaml
count:
  type: integer
  mandatory: true
  minimum: 0
  maximum: 1000
```

```yaml
count: {type: integer, mandatory: true, minimum: 0, maximum: 1000}
```

## 3 Model at a glance {#model-at-a-glance}

This reduced version of the [packaged survey model](../examples/survey/form-model.yaml) shows both sheet layouts, links between sheets and rules on rows and fields.

```yaml
schema_version: "1.0.0"
form:
  id: survey
  version: "1.0.0"
  kind: workbook
sheets:
  Metadata:
    layout:
      kind: cells
    fields:
      contact_email:
        location: C4
        type: email
        reference:
          catalogue: registries
          table: contacts
          lookup: email
          severity: warning
  Observations:
    layout:
      kind: table
      start_row: 6
    primary_key: [station, observation_id]
    fields:
      station:
        type: string
      observation_id:
        type: string
  Samples:
    layout:
      kind: table
      start_row: 6
    primary_key: [station, observation_id, sample_no]
    parent_key:
      sheet: Observations
    fields:
      station:
        type: string
      observation_id:
        type: string
      sample_no:
        type: integer
        sequence:
          start: 1
          group_by: [station, observation_id]
  Notes:
    layout:
      kind: table
      start_row: 6
    parent_key:
      sheet: Observations
    unique_key: [station, observation_id, category]
    at_least_one:
      fields: [category, count, confirmed]
      severity: warning
    fields:
      station:
        type: string
        mandatory: true
      observation_id:
        type: string
        mandatory: true
      category:
        type: string
      count:
        type: integer
        minimum: 0
      confirmed:
        type: boolean
```

## 4 Model structure {#model-structure}

The top-level properties describe the model as a whole.

Table: Syntax of the form model

| Property                            | Required | Purpose                                         |
| ----------------------------------- | -------- | ----------------------------------------------- |
| [`schema_version`](#schema-version) | Yes      | Identifies the YAML schema.                     |
| [`form`](#form)                     | Yes      | Identifies the model, its version and its kind. |
| [`sheets`](#worksheets-and-layouts) | Yes      | Declares the sheets in the model.               |

[`schema_version`]{#schema-version} identifies the YAML format used by the model. Different versions of a form model can use the same schema version. The supported value is the string `"1.0.0"`.

The survey declares this version at the top level.

```yaml
schema_version: "1.0.0"
```

## 5 Model identity ([`form`]{#form}) {#model-identity}

The `form` entry identifies a model by name and version so you can select the definition that matches your data.

The survey declares its identity as follows.

```yaml
form:
  id: survey
  version: "1.0.0"
  kind: workbook
```

Table: Syntax of `form`

| Property                   | Required | Purpose                                        |
| -------------------------- | -------- | ---------------------------------------------- |
| [`id`](#form-id)           | Yes      | Names the form model.                          |
| [`version`](#form-version) | Yes      | Identifies the model version.                  |
| [`kind`](#form-kind)       | Yes      | Selects the kind of input or output described. |

### 5.1 ID (`id`) {#form-id}

The model ID identifies the same form across its versions. It starts with an ASCII letter and can then contain letters, digits, dots, underscores or hyphens.

### 5.2 Version (`version`) {#form-version}

The version lets you select a specific revision of a form model. Use a non-empty string.

For example, the survey uses `"1.0.0"`.

When a change affects what the model expects from the data, keep the existing YAML file and save a new definition with a new `form.version`. This lets you keep using the previous model for existing workbooks or data extracts. The model version is independent of the schema version.

When you migrate a model to a newer schema version, keep the original YAML file and save the migrated definition with a new `form.version`.

### 5.3 Kind (`kind`) {#form-kind}

The kind determines which layouts the model can use to describe the data.

A `workbook` model describes an Excel workbook. A `tabular` model describes data organised in rows and columns.

Database extracts and CSV files are examples. The YAML below describes a survey extract.

```yaml
schema_version: "1.0.0"
form:
  id: survey-extract
  version: "1.0.0"
  kind: tabular
sheets:
  Observations:
    layout:
      kind: table
      start_row: 1
    fields:
      station:
        type: string
      observation_id:
        type: string
```

## 6 Sheets (`sheets`) {#worksheets-and-layouts}

`sheets` lists one or more Excel worksheets or tables that the model expects.

- For a `workbook` model, use the Excel sheet name.
- For a `tabular` model, use the table identifier.

In both cases, names must be unique regardless of case. Every declared entry is required. The order under `sheets` determines the expected order.

Declare each sheet’s settings in its own entry. Omit a sheet from the model if you want to ignore it.

Table: Syntax of a sheet entry

| Entry                                                             | Required | Sheet type | Purpose                                             |
| ----------------------------------------------------------------- | -------- | ---------- | --------------------------------------------------- |
| [`layout`](#layout)                                               | Yes      | All        | Describes how the data is arranged.                 |
| [`fields`](#fields)                                               | Yes      | All        | Declares the fields and their constraints.          |
| [Table sheet keys and relationships](#keys-and-relationships)     | No       | `table`    | Defines how rows are identified, linked or checked. |

## 7 Sheet layout (`layout`) {#layout}

The layout tells the reader where to find values in a sheet.

This example shows how the survey declares the layouts for `Metadata` and `Observations`.

```yaml
sheets:
  Metadata:
    layout:
      kind: cells
  Observations:
    layout:
      kind: table
      start_row: 6
```

Table: Syntax of `layout`

| Property                         | Required | Sheet type       | Purpose                                     |
| -------------------------------- | -------- | ---------------- | ------------------------------------------- |
| [`kind`](#layout-kind)           | Yes      | All              | Selects the sheet type.                     |
| [`start_row`](#layout-start-row) | Yes      | `table`          | Gives the first data row after the preamble. |

### 7.1 Sheet type (`kind`) {#layout-kind}

Choose the sheet type that describes how its values are arranged.

- **`cells`** gives each field a fixed Excel address. This layout is available only when the model declares [`form.kind: workbook`](#form-kind).
- **`table`** is available for both `workbook` and `tabular` models. It uses one row per record and one column per field. The order of fields in the YAML determines the column order.

The R accessor [get_minimum_sheet_dimensions()](https://ultreia-io.github.io/form.model/reference/get_minimum_sheet_dimensions.html) returns the derived dimensions. A fixed-cell layout uses the largest declared row and column coordinates. A table’s width is the number of fields and its height depends on its records.

### 7.2 First data row (`start_row`) {#layout-start-row}

`start_row` gives the first data row in a `table` sheet. It is required and must be an integer of at least `1`. Earlier rows form the preamble.

## 8 Table sheet keys and relationships {#keys-and-relationships}

In a `table` sheet, use keys to identify rows or link them across sheets, and row constraints to check what each row contains.

Table: Syntax of sheet keys and row constraints

| Property                            | Purpose                                                                |
| ----------------------------------- | ---------------------------------------------------------------------- |
| [`primary_key`](#primary-keys)      | Identifies each row through one or more fields.                        |
| [`parent_key`](#parent-keys)        | Links a child row to the primary key of an earlier sheet.              |
| [`unique_key`](#unique-key)         | Requires combinations of supplied fields to be unique.                 |
| [`at_least_one`](#row-completeness) | Requires a value in at least one selected field on each populated row. |

A sheet key must name fields declared on that sheet.

### 8.1 Primary keys (`primary_key`) {#primary-keys}

`primary_key` is a list of one or more distinct field names declared on the sheet.

In the data, each record must supply a value for every field in the key. The combination of those values must be unique across records in the sheet.

In the survey’s `Observations` sheet, `station` and `observation_id` form the primary key.

```yaml
sheets:
  Observations:
    primary_key: [station, observation_id]
```

In the example rows, `station` is the field name and `station-north` is one value entered in that field.

Table: Primary key checks on example observations

| Station         | Observation ID | Primary key result |
| --------------- | -------------- | ------------------ |
| `station-north` | `OBS-001`      | Passes             |
| `station-south` | `OBS-001`      | Passes             |
| `station-north` | `OBS-002`      | Duplicate key      |
| `station-north` | `OBS-002`      | Duplicate key      |
| `station-north` | *Blank*        | Incomplete key     |

In these rows, two stations can use `OBS-001`. The two rows with `station-north` and `OBS-002` are reported as duplicates.

### 8.2 Parent keys (`parent_key`) {#parent-keys}

In the survey, a parent key links each sample to the observation it belongs to.

Table: Syntax of `parent_key`

| Property | Required | Available values                                                                 |
| -------- | -------- | -------------------------------------------------------------------------------- |
| `sheet`  | Yes      | The name of an earlier table sheet with a primary key.                           |
| `fields` | No       | A non-empty list of distinct field names from the child sheet, in the order of the parent’s primary key.     |

The child and parent key must have the same number of components. Corresponding fields must have the same type. Use `fields` when the child names differ.

In this example, a variant of `Samples` uses `site` for `station` and `observation` for `observation_id` in `Observations`.

```yaml
sheets:
  Observations:
    primary_key: [station, observation_id]
  Samples:
    parent_key:
      sheet: Observations
      fields: [site, observation]
```

> **Convention over configuration**
>
> When the two sheets use the same names for their key fields, you can omit `fields`.
>
> The `Samples` example uses `station` and `observation_id` from the primary key of `Observations`.
>
> ```yaml
> sheets:
>   Samples:
>     parent_key:
>       sheet: Observations
> ```

Suppose `Observations` contains `OBS-001` at `station-north` and `OBS-002` at `station-south`. The parent-key check uses the station and observation ID together.

Table: Parent key checks on example samples

| Station         | Observation ID | Sample number | Parent key result       |
| --------------- | -------------- | ------------- | ----------------------- |
| `station-north` | `OBS-001`      | `1`           | Passes                  |
| `station-south` | `OBS-002`      | `1`           | Passes                  |
| `station-south` | `OBS-001`      | `1`           | No matching observation |

### 8.3 Unique key (`unique_key`) {#unique-key}

List one or more distinct field names from the sheet in `unique_key`. Their combination must be unique whenever all those fields are filled.

The check applies to rows with valid values in every key field. Each row with a duplicate complete key produces an error. When a sheet declares both a primary key and a unique key, validation checks them independently.

In the survey’s `Notes` sheet, the unique key combines the station, observation ID and category. The last column shows what would happen if the same fields formed a primary key.

```yaml
sheets:
  Notes:
    unique_key: [station, observation_id, category]
```

Table: Unique and primary key checks on example notes

| Station         | Observation ID | Category   | With `unique_key` | With `primary_key` |
| --------------- | -------------- | ---------- | ----------------- | ------------------ |
| `station-north` | `OBS-001`      | `weather`  | Passes            | Passes             |
| `station-north` | `OBS-001`      | *Blank*    | Row skipped       | Incomplete key     |
| `station-north` | `OBS-001`      | *Blank*    | Row skipped       | Incomplete key     |
| `station-south` | `OBS-001`      | `weather`  | Passes            | Passes             |
| `station-north` | `OBS-001`      | `habitat`  | Duplicate key     | Duplicate key      |
| `station-north` | `OBS-001`      | `habitat`  | Duplicate key     | Duplicate key      |

### 8.4 Row completeness (`at_least_one`) {#row-completeness}

Use `at_least_one` when a row can provide its details through any of several fields.

Table: Syntax of `at_least_one`

| Property   | Required | Purpose                                                                 | Available values                                            |
| ---------- | -------- | ----------------------------------------------------------------------- | ----------------------------------------------------------- |
| `fields`   | Yes      | Lists the fields to check.                                              | A non-empty list of distinct field names on the same table. |
| `severity` | No       | Sets how validation reports a row with no value in the selected fields. | `error` (default), `warning` or `info`.                     |

```yaml
sheets:
  Notes:
    at_least_one:
      fields: [category, count, confirmed]
      severity: warning
```

A row is populated when any declared field has a value after data preparation, using the validator’s missing-value policy. Zero and `false` count as supplied values.

In `Notes`, the check looks for at least one of `category`, `count` and `confirmed`.

Table: Row completeness checks on example notes

| Station         | Observation ID | Category  | Count   | Confirmed | `at_least_one` result |
| --------------- | -------------- | --------- | ------- | --------- | --------------------- |
| `station-north` | `OBS-001`      | `weather` | *Blank* | *Blank*   | Passes                |
| `station-north` | `OBS-001`      | *Blank*   | `0`     | *Blank*   | Passes                |
| `station-north` | `OBS-001`      | *Blank*   | *Blank* | `false`   | Passes                |
| `station-north` | `OBS-001`      | *Blank*   | *Blank* | *Blank*   | Warning               |
| *Blank*         | *Blank*        | *Blank*   | *Blank* | *Blank*   | Row skipped           |

The fourth row is populated by the station and observation ID. It raises a warning because all three selected fields are blank.

> **Convention over configuration**
>
> You can omit `severity` to report an incomplete row as an error.

## 9 Fields (`fields`) {#fields}

Every declared sheet must contain at least one field. A field represents a cell in a `cells` sheet or a column in a `table` sheet.

Table: Syntax of a field

| Entry                                   | Required | Sheet type | Purpose                                          |
| --------------------------------------- | -------- | ---------- | ------------------------------------------------ |
| [`type`](#field-types)                   | Yes      | All        | Specifies the kind of value the field accepts.   |
| [`location`](#field-location)            | Yes      | `cells`    | Gives the field’s Excel address.                 |
| [Field constraints](#field-constraints) | No       | Varies     | Set rules for a field’s presence or values.      |

A field must declare a `type`. A fixed-cell field must also declare a `location`.

The survey shows both cases in this example.

```yaml
sheets:
  Metadata:
    layout:
      kind: cells
    fields:
      comment:
        type: string
        location: C5
  Observations:
    layout:
      kind: table
      start_row: 6
    fields:
      station:
        type: string
      count:
        type: integer
```

In `Metadata`, `comment` occupies cell C5. In `Observations`, `station` and `count` occupy columns A and B, and records start on row 6.

### 9.1 Field types (`type`) {#field-types}

A field’s type describes what its values represent and determines which checks apply.

In `Observations`, `count` is an integer.

```yaml
count:
  type: integer
```

Table: Supported field types

| Type        | Available values                                         |
| ----------- | -------------------------------------------------------- |
| `string`    | Text.                                                    |
| `email`     | Text in email address format.                            |
| `integer`   | A finite number without a fractional part.               |
| `number`    | A finite number.                                         |
| `latitude`  | A number in decimal degrees, from −90 to 90 inclusive.   |
| `longitude` | A number in decimal degrees, from −180 to 180 inclusive. |
| `boolean`   | `true` or `false`.                                       |
| `date`      | A calendar date in `YYYY-MM-DD` format.                  |
| `datetime`  | A UTC timestamp in `YYYY-MM-DDTHH:MM:SSZ` format.        |

### 9.2 Field location (`location`) {#field-location}

Use `location` only in a `cells` sheet. Give each field an Excel address. Addresses use uppercase A1 notation, must be distinct and must fit within Excel’s limits. Validation treats a declared cell outside the supplied grid as empty.

In the survey model, this declaration places `contact_email` in cell C4 of `Metadata`.

```yaml
contact_email:
  type: email
  location: C4
```

## 10 Field constraints {#field-constraints}

Once a field has a type, you can specify when it needs a value and what rules that value must satisfy.

Table: Syntax of field constraints and catalogue bindings

| Property                            | Sheet type       | Field types                                  | Purpose                                            |
| ----------------------------------- | ---------------- | -------------------------------------------- | -------------------------------------------------- |
| [`mandatory`](#mandatory)           | All              | All                                          | Requires a supplied value.                         |
| [`required_field`](#required-field) | All              | All                                          | Requires a value when another field has a value.   |
| [`enum`](#enum)                     | All              | `string`, `email`, `integer`, `number`         | Restricts values to a list.                        |
| [`reference`](#catalogue-bindings)  | All              | `string`, `email`                            | Selects a catalogue lookup.                        |
| [`unique`](#unique)                 | `table`          | All                                          | Requires distinct values across rows.              |
| [`sequence`](#sequence)             | `table`          | `integer`, `string`                          | Checks consecutive numbering in sheet order.       |
| [`pattern`](#pattern)               | All              | `string`, `email`, `date`, `datetime`        | Requires a value to match a regular expression.    |
| [`minimum`](#minimum)               | All              | `integer`, `number`, `latitude`, `longitude` | Sets a lower bound.                     |
| [`maximum`](#maximum)               | All              | `integer`, `number`, `latitude`, `longitude` | Sets an upper bound.                     |
| [`minimum_field`](#minimum-field)   | All              | `integer`, `number`, `latitude`, `longitude` | Takes a lower bound from another field. |
| [`maximum_field`](#maximum-field)   | All              | `integer`, `number`, `latitude`, `longitude` | Takes an upper bound from another field. |

Several constraints can apply to the same field.

In the survey’s `Observations` sheet, supplying `length` requires `unit`, and `enum` limits the units you can enter.

```yaml
fields:
  length:
    type: number
    minimum: 0
  unit:
    type: string
    required_field: length
    enum: [cm, m]
```

A length of `0` still requires a unit.

> **Convention over configuration**
>
> Omit `severity` to report a constraint violation as an error. Set it to
> `warning` or `info` on the constraint itself to change how a finding is
> reported. For `enum`, `pattern` and the four bounds, use the mapping form
> when setting severity. For `sequence`, add `severity` alongside `start`
> and `group_by`.

### 10.1 Mandatory value (`mandatory`) {#mandatory}

Set `mandatory: true` when a fixed cell or a field in each record must have a value. The default is `false`.

In `Metadata`, the submission identifier must be supplied.

```yaml
submission:
  type: string
  location: C2
  mandatory: true
```

> **Convention over configuration**
>
> You can omit `mandatory: true` when a field is part of a primary key because every field in the key is required.

### 10.2 Conditional presence (`required_field`) {#required-field}

Set `required_field` to the name of another field on the same sheet. A value in that field makes the current field mandatory.

For example, a supplied length in `Observations` requires a unit.

```yaml
unit:
  type: string
  required_field: length
```

For a table, the condition uses the values on the same row. Zero counts as a supplied value. Two fields can require each other, and each must name a different field from itself.

In this example, the unit may also be supplied on its own.

### 10.3 Allowed values (`enum`) {#enum}

Use `enum` to list the allowed values for a `string`, `email`, `integer` or `number` field.

Table: Syntax of `enum`

| Property      | Required | Purpose                                 | Available values             |
| ------------- | -------- | --------------------------------------- | ---------------------------- |
| `values`      | Yes      | Lists the allowed values.               | A non-empty list.            |
| `ignore_case` | No       | Controls case matching for text fields. | `true` (default) or `false`. |
| `severity`    | No       | Sets the severity of a value outside the list. | `error` (default), `warning` or `info`. |

```yaml
unit:
  type: string
  enum:
    values: [cm, m]
    severity: warning
```

Supply a non-empty list of distinct, non-null values matching the field type and its bounds and pattern.

> **Convention over configuration**
>
> Use the list shorthand when the default severity and case matching are
> suitable. Text fields match case-insensitively by default.
>
> ```yaml
> unit:
>   type: string
>   enum: [cm, m]
> ```

In the `Observations` example, the unit `CM` passes because the comparison ignores case by default.

Quote numeric-looking text codes.

For example, write `enum: ["01", "02"]`.

### 10.4 Unique field values (`unique`) {#unique}

On a `table` sheet, set `unique: true` to require distinct supplied values in a column. The default is `false`. A `cells` sheet cannot use `unique: true`.

In `Equipment`, each supplied serial number must be distinct across rows.

```yaml
serial:
  type: string
  unique: true
```

Case matters for text fields.

For example, `ABC` and `abc` are distinct values.

### 10.5 Consecutive numbering (`sequence`) {#sequence}

Use `sequence` when records must be numbered consecutively within each group.

Table: Syntax of `sequence`

| Property   | Required | Available values                                                |
| ---------- | -------- | --------------------------------------------------------------- |
| `start`    | Yes      | The first integer in each group’s sequence.                     |
| `group_by` | Yes      | A non-empty list of distinct field names on the same sheet.     |
| `severity` | No       | `error` (default), `warning` or `info`. |

```yaml
sample_no:
  type: integer
  sequence:
    start: 1
    group_by: [station, observation_id]
```

The group cannot include the field being numbered.

Each station and observation has its own sequence. The table shows the check when rows from two stations are interleaved.

Table: Sequence checks on example samples

| Station         | Observation ID | Sample number | Expected number | Sequence result |
| --------------- | -------------- | ------------- | --------------- | --------------- |
| `station-north` | `OBS-001`      | `1`           | `1`             | Passes          |
| `station-south` | `OBS-001`      | `1`           | `1`             | Passes          |
| `station-north` | `OBS-001`      | `2`           | `2`             | Passes          |
| `station-north` | `OBS-001`      | `4`           | `3`             | Out of sequence |

For text identifiers, the check compares their numeric values while preserving the original text.

### 10.6 Value format (`pattern`) {#pattern}

Use `pattern` to require a value to match a non-empty regular expression in PCRE syntax.

This example requires `OBS-` followed by exactly three digits.

```yaml
observation_id:
  type: string
  pattern: '^OBS-[0-9]{3}$'
```

An expression alone uses `error` severity. Use a mapping with `value` to set a
different severity for findings from this check.

```yaml
observation_id:
  type: string
  pattern: {value: '^OBS-[0-9]{3}$', severity: warning}
```

The supported severities are `error`, `warning` and `info`. A mapping with no
`severity` also defaults to `error`.

For a text field with both a four-digit pattern and consecutively numbered values, `"0001"` and `"0003"` both match the pattern. The sequence check expects `"0002"` on the second row.

### 10.7 Minimum value (`minimum`) {#minimum}

Set `minimum` to the lowest allowed numeric value. For `integer` fields, use a bound with no fractional part.

```yaml
count:
  type: integer
  minimum: 0
```

The count must be greater than or equal to zero. All four bounds allow equality by default. Set `exclusive: true` to require a strict comparison.

For example, `minimum: {value: 0, exclusive: true}` requires a positive value.
Use `severity: warning` in the same mapping to report a warning when the check
finds a zero or negative value.

### 10.8 Maximum value (`maximum`) {#maximum}

Set `maximum` to the highest allowed numeric value. For `integer` fields, use a bound with no fractional part.

```yaml
humidity_percentage:
  type: number
  maximum: 100
```

In this example, the percentage must be less than or equal to 100%.

Use `maximum: {value: 100, exclusive: true}` to require a value below 100.

If you declare both `minimum` and `maximum`, the minimum must be less than or equal to the maximum. Equal bounds must both be inclusive.

### 10.9 Lower limit from another field (`minimum_field`) {#minimum-field}

Use another field on the same sheet with the same numeric type as the lower bound. The comparison uses supplied, valid values from the same record.

```yaml
end_depth:
  type: number
  minimum_field: {field: start_depth, exclusive: true}
```

Here the end depth must exceed the start depth. Use `minimum_field: start_depth` to allow equal depths.

### 10.10 Upper limit from another field (`maximum_field`) {#maximum-field}

Set `maximum_field` to the name of another field on the same sheet with the same numeric type.

The check compares supplied, valid values and accepts equality by default. In a table, it compares values from the same row.

```yaml
minimum_length:
  type: number
  maximum_field: maximum_length
```

A sample row with both lengths set to `2` passes. A minimum of `3` paired with a maximum of `2` produces a finding.

Use `maximum_field: {field: maximum_length, exclusive: true}` to require the minimum length to be strictly smaller. Include `severity: warning` in the mapping to report a warning for a value outside the bound.

## 11 Catalogue bindings (`reference`) {#catalogue-bindings}

A field’s `reference` entry selects a lookup from the [catalogue configuration](https://ultreia-io.github.io/form.model/03-catalogues.html).

Catalogue lookups compare text, so only `string` and `email` fields can declare a binding.

Table: Syntax of `reference`

| Property                          | Required | Purpose                                            |
| --------------------------------- | -------- | -------------------------------------------------- |
| [`catalogue`](#binding-catalogue) | Yes      | Selects the catalogue.                             |
| [`table`](#binding-table)         | Yes      | Selects the table.                                 |
| [`lookup`](#binding-lookup)       | Yes      | Selects the search to use.                         |
| [`severity`](#binding-severity)   | No       | Sets how validation reports a value with no match. |

The `contact_email` field in `Metadata` uses the following binding to check addresses against the catalogue’s contact records.

```yaml
sheets:
  Metadata:
    fields:
      contact_email:
        location: C4
        type: email
        reference:
          catalogue: registries
          table: contacts
          lookup: email
          severity: warning
```

The model derives the required catalogue tables from these field bindings. When preparing lookups, `form.model` checks the three names against the catalogue configuration.

### 11.1 Catalogue (`catalogue`) {#binding-catalogue}

Use a catalogue name from the configuration.

The example selects `registries`, which contains the survey’s contact records.

### 11.2 Table (`table`) {#binding-table}

Use a table ID declared in the selected catalogue.

Within `registries`, the `contacts` table contains the records to search.

### 11.3 Lookup (`lookup`) {#binding-lookup}

Use a lookup name declared for the selected table.

The `email` lookup searches the contacts by email address.

### 11.4 Severity (`severity`) {#binding-severity}

Set `severity` to `error` or `warning`.

The example reports a warning when the email address has no match.

> **Convention over configuration**
>
> You can omit `severity` to report a missing match as an error.
