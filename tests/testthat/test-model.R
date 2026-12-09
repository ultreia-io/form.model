test_that("installed resources and ordered accessors work independently of cwd", {
  m <- example_model()
  expect_s3_class(m, "form_model")
  expect_identical(m$form$id, "survey")
  expect_true(check_form_model(form_definition(m))$valid)
  expect_identical(names(get_form_fields(m, "Metadata")),
                   c("Metadata.submission", "Metadata.date", "Metadata.contact_email", "Metadata.comment"))
  expect_identical(names(get_form_sheets(m)), c("Metadata", "Observations", "Samples", "Measurements", "Equipment", "Notes"))
  expect_identical(get_form_catalogue_table_ids(m),
                   list(code_lists = list("observers", "stations"), registries = list("contacts")))
  expect_identical(get_form_sheet_layout(m, "Observations")$start_row, 6L)
  expect_identical(get_form_field(m, "Observations.unit")$enum, list("cm", "m"))
  expect_identical(get_form_field(m, "Observations.station")$reference$severity, "error")
  expect_identical(get_form_sheets(m)$Samples$parent_key$sheet, "Observations")
  expect_identical(get_form_sheets(m)$Measurements$parent_key$sheet, "Samples")
  expect_identical(get_form_field(m, "Samples.minimum_length")$maximum_field, "maximum_length")
  expect_identical(get_form_field(m, "Samples.sample_no")$sequence$start, 1L)
  expect_true(get_form_field(m, "Equipment.serial")$unique)
  expect_identical(get_form_metadata(m)$schema_version, "1.0.0")
  expect_identical(get_form_metadata(m)$form$version, "1.0.0")
  expect_output(print(m), "survey @ 1.0.0")
  expect_output(print(check_form_model(form_definition(m))), "valid")
  expect_output(print(check_form_model(list())), "invalid")
  expect_error(get_form_fields(m, "absent"), "unknown sheet")
  expect_error(get_form_field(m, "absent"), "unknown field")
  expect_error(get_form_sheet_layout(m, "absent"), "unknown sheet")
  expect_error(form_definition(list()), class = "model_form_error")
})

test_that("compact declarations expose effective field values", {
  m <- example_model()
  expect_identical(names(m$sheets$Metadata$fields), c("submission", "date", "contact_email", "comment"))
  expect_false("mandatory" %in% names(m$sheets$Metadata$fields$comment))
  expect_identical(m$sheets$Observations$fields$station$reference, list(catalogue = "code_lists", table = "stations", lookup = "code"))
  expect_false(get_form_field(m, "Metadata.comment")$mandatory)
  expect_true(get_form_field(m, "Metadata.submission")$mandatory)
  expect_identical(get_form_field(m, "Observations.count")$column, 2L)
  expect_identical(get_form_field(m, "Observations.station")$reference$severity, "error")

  d <- form_definition(m)
  d$form$version <- "1.1.0"
  revised <- as_form_model(d)
  expect_identical(get_form_metadata(revised)$form$version, "1.1.0")
  expect_identical(get_form_metadata(m)$form$version, "1.0.0")
  schema <- read_form_schema()
  schema$contract_version <- "changed"
  expect_identical(read_form_schema()$contract_version, "1.0.0")
  expect_error(read_form_schema("2"), "unsupported schema")
})

test_that("selection requires exact form identity and rejects ambiguity", {
  path <- example_path()
  expect_identical(select_form_model(path, "survey", "1.0.0"), example_model())
  expect_s3_class(select_form_model("examples/survey/form-model.yaml", "survey", "1.0.0", "form.model"), "form_model")
  expect_error(select_form_model(path, "Survey", "1.0.0"), "matched 0")
  expect_error(select_form_model(path, "survey", "1.0"), "matched 0")
  expect_error(select_form_model(c(path, path), "survey", "1.0.0"), "matched 2")
  expect_error(select_form_model(character(), "x", "1"), "paths")
  expect_error(select_form_model(path, "survey", 1), "version")
  expect_error(select_form_model(c(path, yaml_file("invalid")), "survey", "1.0.0"), "expected mapping")
})

test_that("resources and argument errors are explicit", {
  expect_error(resolve_package_resource_path("../DESCRIPTION", "form.model"), "parent traversal")
  expect_error(resolve_package_resource_path("/tmp/missing", "form.model"), "relative path")
  expect_error(resolve_package_resource_path("DESCRIPTION", "not.a.real.package.123"), "not installed")
  expect_error(resolve_package_resource_path("missing", "form.model"), "does not exist")
  expect_error(resolve_package_resource_path("examples", "form.model"), "file does not exist")
  expect_error(read_form_model(tempfile()), "does not exist")
  expect_error(read_form_model(tempdir()), "regular file")
  expect_error(read_form_model(NA_character_), "nonempty string")
  expect_error(check_form_model(definition(), resource = ""), "nonempty string")
})

test_that("resource symlinks cannot escape their package directory", {
  skip_on_os("windows")
  root <- tempfile("resources-")
  pkg <- file.path(root, "exampleforms")
  dir.create(pkg, recursive = TRUE)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  writeLines(c("Package: exampleforms", "Version: 1.0.0"), file.path(pkg, "DESCRIPTION"))
  outside <- file.path(root, "outside.yaml")
  writeLines("outside: package", outside)
  expect_true(file.symlink(outside, file.path(pkg, "escape.yaml")))
  old <- .libPaths()
  on.exit(.libPaths(old), add = TRUE)
  .libPaths(c(root, old))
  expect_error(resolve_package_resource_path("escape.yaml", "exampleforms"),
               "escapes package", class = "model_form_error")
})

test_that("hidden mutable attributes cannot enter model values", {
  d <- definition()
  attr(d, "state") <- new.env()
  expect_bad(d, "$", "expected mapping")
  d <- definition()
  attr(d$sheets[[1]]$fields[[1]]$type, "state") <- new.env()
  expect_bad(d, ".type", "expected string")
})

test_that("neutral reference bindings preserve declarations and resolve severity", {
  compact_definition <- form_definition(example_model())
  compact_definition$sheets$Observations$fields$station$reference <- list(catalogue = "code_lists", table = "stations", lookup = "code")
  compact <- as_form_model(compact_definition)
  d <- form_definition(compact)
  d$sheets$Observations$fields$station$reference <- list(catalogue = "code_lists", table = "stations", lookup = "code", severity = "error")
  expect_identical(get_form_fields(compact), get_form_fields(as_form_model(d)))
  d$sheets$Observations$fields$station$reference$severity <- "warning"
  expect_identical(get_form_field(as_form_model(d), "Observations.station")$reference,
                   list(catalogue = "code_lists", table = "stations", lookup = "code", severity = "warning"))
  expect_identical(form_definition(compact)$sheets$Observations$fields$station,
                   list(mandatory = TRUE, type = "string", reference = list(catalogue = "code_lists", table = "stations", lookup = "code")))
})

test_that("cell locations decode across column letter boundaries", {
  columns <- c(Z12 = 26, AA12 = 27, AZ12 = 52, BA12 = 53, ZZ12 = 702, AAA12 = 703)
  for (location in names(columns)) {
    d <- definition()
    d$sheets$Metadata$fields$submission$location <- location
    field <- get_form_field(as_form_model(d), "Metadata.submission")
    expect_equal(field[c("row", "column")], list(row = 12, column = unname(columns[[location]])))
    expect_identical(field$location, location)
    expect_false(any(c("row", "column", "constraints") %in% names(d$sheets$Metadata$fields$submission)))
  }
  expect_true(all(vapply(get_form_sheets(example_model()), function(sheet) {
    identical(setdiff(names(sheet), c("primary_key", "parent_key", "unique_key", "at_least_one")), c("layout", "fields"))
  }, logical(1))))
})

test_that("required_field remains one name in declarations and accessors", {
  m <- example_model()
  expect_identical(form_definition(m)$sheets$Observations$fields$unit$required_field, "length")
  expect_identical(get_form_field(m, "Observations.unit")$required_field, "length")
})

test_that("parent keys use the parent's ordered primary key when child fields are omitted", {
  original <- example_model()
  d <- form_definition(original)
  d$sheets$Notes$parent_key$fields <- NULL
  implicit <- as_form_model(d)
  expect_identical(get_form_sheets(implicit)$Notes$parent_key,
                   get_form_sheets(original)$Notes$parent_key)
  expect_identical(get_form_sheets(implicit)$Notes$parent_key$fields, list("station", "observation_id"))
  expect_identical(form_definition(implicit)$sheets$Notes$parent_key, list(sheet = "Observations"))

  names(d$sheets$Notes$fields)[1L] <- "site"
  d$sheets$Notes$unique_key[[1L]] <- "site"
  expect_bad(d, "$.sheets.Notes.parent_key", "unknown child field: station")
  d$sheets$Notes$parent_key$fields <- list("site", "observation_id")
  explicit <- as_form_model(d)
  expect_identical(get_form_sheets(explicit)$Notes$parent_key$fields, list("site", "observation_id"))
})

test_that("inferred parent keys require a declared parent key and compatible child fields", {
  d <- form_definition(example_model())
  d$sheets$Notes$parent_key$fields <- NULL
  changed <- d
  changed$sheets$Notes$parent_key$sheet <- "Missing"
  expect_bad(changed, "$.sheets.Notes.parent_key", "unknown parent sheet")
  changed <- d
  changed$sheets$Observations$primary_key <- NULL
  expect_bad(changed, "$.sheets.Notes.parent_key", "parent sheet must declare a primary key")
  changed <- d
  changed$sheets$Notes$fields$observation_id$type <- "integer"
  expect_bad(changed, "$.sheets.Notes.parent_key", "same types as the parent primary key")
})

test_that("minimum worksheet dimensions report fixed-cell extents and table layouts", {
  model <- example_model()
  expect_identical(get_minimum_sheet_dimensions(model, "Metadata"),
                   list(row_count = 5L, column_count = 3L))
  expect_identical(get_minimum_sheet_dimensions(model, "Observations"),
                   list(row_count = NULL, column_count = 11L))

  expect_error(get_minimum_sheet_dimensions(model, "absent"), "unknown sheet", class = "model_form_error")
})

test_that("coordinate types accept both endpoints and reject values just outside", {
  for (type in c("latitude", "longitude")) {
    limit <- if (type == "latitude") 90 else 180
    expect_true(form_value_matches_type(-limit, type))
    expect_true(form_value_matches_type(limit, type))
    expect_false(form_value_matches_type(-limit - 0.001, type))
    expect_false(form_value_matches_type(limit + 0.001, type))
  }
})

test_that("unknown field types and numeric dates do not match", {
  expect_false(form_value_matches_type("abc", "unknown"))
  expect_false(form_value_matches_type(20261209L, "date"))
})
