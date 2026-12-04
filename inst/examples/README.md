# Package examples

`survey/` contains the form model, the populated and empty forms, and the catalogue and mapping files used in the guides.

`survey/mapping/mapping.yaml` maps stations and observers from the second catalogue to the survey's existing code lists.

Use `survey/form.yaml` as the starting point for your own form model. The standalone templates below cover catalogue and mapping files.

| Template | Shows |
|----------|-------|
| `catalogues-configuration.example.yaml` | Catalogue tables and exact or name lookups with case settings. |
| `catalogues-sources.example.yaml` | Local, public HTTPS and private HTTPS sources. |
| `mapping.example.yaml` | CSV, source-property and direct lookups, with alternate mappings. |
