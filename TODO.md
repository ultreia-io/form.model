# TODO

1. Improve the form model documentation and guides.
2. Replace the generic survey example with a more concrete workbook and workflow.
3. Define how to version breaking schema changes and document how to migrate existing models.
4. Add schema version constants for the form model, catalogue configuration, catalogue sources, and mapping schemas. For each schema, expose the current version and the list of supported versions.
5. Support optional exclusive bounds for `minimum`, `maximum`, and `maximum_field`. Keep bounds inclusive by default.
6. Add writers for effective form models, catalogue configurations, and catalogue sources. Expand shorthand and make applicable defaults explicit. Keep the YAML readable by the existing loaders, preserve validation and lookup behaviour, and retain environment-variable references for secrets.
7. Add `read_form_catalogue_snapshot()` to load a catalogue snapshot and prepare its lookups for one or more form models.
