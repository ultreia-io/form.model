# 01 - Terminology

These terms describe form models, catalogues and catalogue mappings.

## Main concepts

| Term       | Meaning                                                                                                  |
| ---------- | -------------------------------------------------------------------------------------------------------- |
| Form       | A structured collection of data, such as an Excel workbook or a set of tables extracted from a database. |
| Form model | A versioned YAML definition of the expected sheets, fields, layouts and constraints.                     |
| Consumer   | A package, tool or application that uses a form model to import, export, validate or transform data.     |

## Form model definition

### Structure

| Term                        | Meaning                                                                                                                                        |
| --------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| Workbook model (`workbook`) | Describes an Excel workbook. Its sheets can use fixed cells or tables.                                                                         |
| Tabular model (`tabular`)   | Describes data arranged in tables, such as database extracts or CSV files.                                                                     |
| Sheet                       | A named entry in the model that represents an Excel worksheet or a table.                                                                      |
| Field                       | A named item of data with a declared type. It occupies a fixed cell in a `cells` sheet or a column in a `table` sheet.                         |
| Record                      | One row of related field values in a `table` sheet.                                                                                            |
| Layout                      | The arrangement of field values in a sheet. A fixed-cell layout uses cell addresses. A table layout uses ordered columns and a first data row. |

### Validation declarations

| Term        | Meaning                                                                                 |
|-------------|-----------------------------------------------------------------------------------------|
| Field type  | The kind of value a field accepts, such as text, an integer, a date or a boolean.       |
| Constraint  | A requirement on a field or record, such as requiredness, allowed values or uniqueness. |
| Primary key | One or more fields whose combined values identify a record within a sheet.              |
| Parent key  | Fields that connect a record to the primary key of a record in another sheet.           |

### Catalogue bindings

| Term              | Meaning                                                                             |
|-------------------|-------------------------------------------------------------------------------------|
| Catalogue         | A named collection of tables available from a configured source.                    |
| Catalogue table   | A table of records, such as countries, stations or contacts.                        |
| Lookup            | A named way to find rows in a catalogue table using a column and matching settings. |
| Catalogue binding | The catalogue, table and lookup declared under a field’s `reference` key.           |

## Prepare catalogue lookups

| Term               | Meaning                                                               |
|--------------------|-----------------------------------------------------------------------|
| Catalogue source   | The location and settings used to retrieve a catalogue.               |
| Lookup index       | Prepared data and matching settings used to find catalogue rows.      |
| Alias              | An alternative spelling or code that resolves to a canonical value.   |
| Catalogue cache    | Local copies of files retrieved and verified against their checksums. |
| Prepared catalogues | Searchable records, aliases and lookup settings that can be saved together in an RDS file. |
| Checksum           | A content fingerprint used to verify a file against its catalogue.    |

## Catalogue mapping

| Term                  | Meaning                                                                             |
|-----------------------|-------------------------------------------------------------------------------------|
| Mapping               | A correspondence between source and target catalogue tables.                        |
| Mapping configuration | The versioned YAML declaring the two catalogues and their mappings.                 |
| Source catalogue      | The catalogue whose values are being translated.                                    |
| Target catalogue      | The catalogue in which the required values are resolved.                            |
| Correspondence        | The link from a source value to a value submitted to the target lookup.             |
| Correspondence file   | A CSV containing explicit `source_value` and `target_value` pairs.                  |
| DIRECT mapping        | A target lookup using the input or its CSV correspondence, without a source lookup. |
| REBOUND mapping       | A source lookup that reads another property and submits it to the target lookup.    |
| Mapping alternative   | One selectable correspondence for a target table; alternatives are not fallbacks.   |
| Mapping inputs        | Loaded catalogue data, lookup indexes and CSV correspondences used for resolution.  |
| Mapping result        | One row per input, containing its target value, status and resolution stage.        |
| Unresolved result     | A missing input, missing source record or property, absent match, or ambiguity.     |
| Provenance            | The selected mapping, configuration checksum, catalogue revisions and CSV checksum. |

Mappings are keyed by the target table; values are translated from source to target.

Catalogue aliases belong to individual lookups; correspondences belong to the mapping between catalogues.

DIRECT and REBOUND describe the resolution behaviour; the YAML has no `mode` field.

See the [mapping guide](https://ultreia-io.github.io/form.model/articles/guide-03-use-catalogue-mappings.html) for the configuration and runnable survey examples.

## R object classes

The package uses these classes for checked form models, catalogues and mappings.

| S3 class                         | Role                                                        |
|----------------------------------|-------------------------------------------------------------|
| `form_model`                     | Checked form model and its original definition.             |
| `form_model_check`               | Diagnostics from checking a form model definition.          |
| `catalogue_configuration`        | Catalogue sources and declared lookup policies.             |
| `catalogue_source`               | Retrieval settings, authentication and cache location.      |
| `lookup_index`                   | Catalogue rows and reusable matching indexes.               |
| `mapping_configuration`          | Validated correspondences between two catalogues.           |
| `prepared_catalogue_mapping`     | Prepared catalogue indexes, correspondences and provenance. |
| `catalogue_environment_variable` | Internal marker for a YAML `!env` value, consumed on read.  |

See `read_form_model()` and `check_form_model()` for form model classes.
Catalogue and mapping classes have help pages named `<class>-class`.

```r
# Open the help page for prepared catalogue mappings.
help("prepared_catalogue_mapping-class", package = "form.model")
```

`map_catalogue_values()` returns a data frame with provenance.
