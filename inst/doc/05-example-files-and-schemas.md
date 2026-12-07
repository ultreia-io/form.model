# 05 - Example files and schemas

Download the YAML schemas and the files used in the survey example.

## Get the resources

[Download all schemas and examples (ZIP)](https://ultreia-io.github.io/form.model/form.model-resources.zip).

Keep the survey directory together so the relative paths in its configuration files resolve.

## Schemas

All schema files are in the `schema/` directory.

| File                                                                                   | Purpose                                        |
| -------------------------------------------------------------------------------------- | ---------------------------------------------- |
| [`catalogues-configuration-1.0.0.yaml`](../schema/catalogues-configuration-1.0.0.yaml) | Catalogue tables and lookup settings schema.   |
| [`catalogues-sources-1.0.0.yaml`](../schema/catalogues-sources-1.0.0.yaml)             | Catalogue locations and authentication schema. |
| [`catalogues-mapping-1.0.0.yaml`](../schema/catalogues-mapping-1.0.0.yaml)                                   | Catalogue mapping schema.                      |
| [`form-model-1.0.0.yaml`](../schema/form-model-1.0.0.yaml)                                       | Form model schema.                             |

See the [form model specification](02-form-model.html), the [catalogue specification](03-catalogues.html) and the [catalogue mapping specification](04-catalogues-mapping.html) for the YAML properties.

## Example downloads

All paths below are relative to `examples/survey/`, which contains the workbooks, catalogues and mapping.

### Survey form and catalogues

| File                                                                             | Purpose                           |
| -------------------------------------------------------------------------------- | --------------------------------- |
| [`form-empty.xlsx`](../examples/survey/form-empty.xlsx)                          | Empty survey form.                |
| [`form.xlsx`](../examples/survey/form.xlsx)                                      | Populated survey form.            |
| [`form-model.yaml`](../examples/survey/form-model.yaml)                                      | Survey form model.                |
| [`README.md`](https://ultreia-io.github.io/form.model/examples/survey/README.md) | Directory layout and usage notes. |

#### Incoming configuration

| File                                                                                                                        | Purpose                              |
| --------------------------------------------------------------------------------------------------------------------------- | ------------------------------------ |
| [`catalogues/incoming/catalogues-configuration.yaml`](../examples/survey/catalogues/incoming/catalogues-configuration.yaml) | Table and lookup settings.           |
| [`catalogues/incoming/catalogues-sources.yaml`](../examples/survey/catalogues/incoming/catalogues-sources.yaml)             | Locations of the bundled catalogues. |

#### Target configuration

| File                                                                                                                    | Purpose                              |
| ----------------------------------------------------------------------------------------------------------------------- | ------------------------------------ |
| [`catalogues/target/catalogues-configuration.yaml`](../examples/survey/catalogues/target/catalogues-configuration.yaml) | Table and lookup settings.           |
| [`catalogues/target/catalogues-sources.yaml`](../examples/survey/catalogues/target/catalogues-sources.yaml)             | Locations of the bundled catalogues. |

### Mapping files

| File                                                              | Purpose                                                      |
| ----------------------------------------------------------------- | ------------------------------------------------------------ |
| [`mapping/catalogues-mapping.yaml`](../examples/survey/mapping/catalogues-mapping.yaml) | Station and observer correspondences between the catalogues. |

### Mapping correspondence CSV

| File                                                                                              | Purpose                                               |
| ------------------------------------------------------------------------------------------------- | ----------------------------------------------------- |
| [`mapping/correspondences/stations.csv`](../examples/survey/mapping/correspondences/stations.csv) | Explicit source station IDs and target station codes. |

### Incoming code lists

| File                                                                                                                              | Purpose                                                 |
| --------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------- |
| [`catalogues/incoming/code_lists/catalogue_aliases.csv`](../examples/survey/catalogues/incoming/code_lists/catalogue_aliases.csv) | Aliases attached to individual catalogue lookups.       |
| [`catalogues/incoming/code_lists/catalogue.csv`](../examples/survey/catalogues/incoming/code_lists/catalogue.csv)                 | Table IDs, paths, versions, source dates and checksums. |
| [`catalogues/incoming/code_lists/catalogue.yaml`](../examples/survey/catalogues/incoming/code_lists/catalogue.yaml)               | Catalogue publication metadata and checksum.            |
| [`catalogues/incoming/code_lists/observers.csv`](../examples/survey/catalogues/incoming/code_lists/observers.csv)                 | Observer reference records.                             |
| [`catalogues/incoming/code_lists/stations.csv`](../examples/survey/catalogues/incoming/code_lists/stations.csv)                   | Station reference records.                              |

### Target code lists

| File                                                                                                                          | Purpose                                                 |
| ----------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------- |
| [`catalogues/target/code_lists/catalogue_aliases.csv`](../examples/survey/catalogues/target/code_lists/catalogue_aliases.csv) | Aliases attached to individual catalogue lookups.       |
| [`catalogues/target/code_lists/catalogue.csv`](../examples/survey/catalogues/target/code_lists/catalogue.csv)                 | Table IDs, paths, versions, source dates and checksums. |
| [`catalogues/target/code_lists/catalogue.yaml`](../examples/survey/catalogues/target/code_lists/catalogue.yaml)               | Catalogue publication metadata and checksum.            |
| [`catalogues/target/code_lists/observers.csv`](../examples/survey/catalogues/target/code_lists/observers.csv)                 | Observer reference records.                             |
| [`catalogues/target/code_lists/stations.csv`](../examples/survey/catalogues/target/code_lists/stations.csv)                   | Station reference records.                              |

### Contact registry

| File                                                                                                                          | Purpose                                                 |
| ----------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------- |
| [`catalogues/target/registries/catalogue_aliases.csv`](../examples/survey/catalogues/target/registries/catalogue_aliases.csv) | Aliases attached to individual catalogue lookups.       |
| [`catalogues/target/registries/catalogue.csv`](../examples/survey/catalogues/target/registries/catalogue.csv)                 | Table IDs, paths, versions, source dates and checksums. |
| [`catalogues/target/registries/catalogue.yaml`](../examples/survey/catalogues/target/registries/catalogue.yaml)               | Catalogue publication metadata and checksum.            |
| [`catalogues/target/registries/contacts.csv`](../examples/survey/catalogues/target/registries/contacts.csv)                   | Contact registry records.                               |
