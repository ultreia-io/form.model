test_that("missing lookup definitions fail before retrieving tables", {
  form_model <- form.model::read_form_model("examples/survey/form-model.yaml", "form.model")
  for (missing in c("catalogue", "table", "lookup")) local({
    catalogue_configuration <- read_survey_catalogues()
    if (missing == "catalogue") catalogue_configuration$catalogues$code_lists <- NULL
    if (missing == "table") catalogue_configuration$catalogues$code_lists$tables$stations <- NULL
    if (missing == "lookup") catalogue_configuration$catalogues$code_lists$tables$stations$code <- NULL
    local_mocked_bindings(load_catalogue_tables = function(...) stop("Unexpected retrieval"))
    expect_error(prepare_form_catalogue_lookups(form_model, catalogue_configuration),
      "Unknown reference lookup: code_lists/stations/code", fixed = TRUE)
  })
})

test_that("missing table columns produce an explicit binding error", {
  form_model <- form.model::read_form_model("examples/survey/form-model.yaml", "form.model")
  catalogue_configuration <- read_survey_catalogues()
  cache_directory <- withr::local_tempdir()
  for (catalogue in names(catalogue_configuration$catalogues))
    catalogue_configuration$catalogues[[catalogue]]$source$cache <- cache_directory
  original_retrieval <- load_catalogue_tables
  local_mocked_bindings(load_catalogue_tables = function(...) {
    reference_tables <- original_retrieval(...)
    if ("stations" %in% names(reference_tables$data)) reference_tables$data$stations$code <- NULL
    reference_tables
  })
  expect_error(prepare_form_catalogue_lookups(form_model, catalogue_configuration),
    "Missing lookup column: stations.code", fixed = TRUE)
})

test_that("forms without references need no catalogue retrieval", {
  form_definition <- form.model::form_definition(
    form.model::read_form_model("examples/survey/form-model.yaml", "form.model"))
  for (sheet in names(form_definition$sheets))
    for (field in names(form_definition$sheets[[sheet]]$fields))
      form_definition$sheets[[sheet]]$fields[[field]]$reference <- NULL
  form_model <- form.model::as_form_model(form_definition)
  catalogue_configuration <- read_survey_catalogues()
  local_mocked_bindings(load_catalogue_tables = function(...) stop("Unexpected retrieval"))
  prepared_references <- prepare_form_catalogue_lookups(form_model, catalogue_configuration)
  expect_identical(get_form_catalogue_table_ids(form_model), list())
  expect_length(prepared_references$references, 0L)
  expect_identical(form.model::form_definition(prepared_references$model), form_definition)
  expect_null(attr(form_model, "reference_lookups"))
})

test_that("model references reuse loaded catalogue tables and reject incomplete snapshots", {
  form_model <- example_model()
  configuration <- read_survey_catalogues()
  cache_directory <- withr::local_tempdir()
  for (catalogue in names(configuration$catalogues))
    configuration$catalogues[[catalogue]]$source$cache <- cache_directory
  catalogues <- list(
    code_lists = load_catalogue_tables(c("stations", "observers"), configuration$catalogues$code_lists$source),
    registries = load_catalogue_tables("contacts", configuration$catalogues$registries$source))
  local_mocked_bindings(load_catalogue_tables = function(...) stop("Unexpected retrieval"))

  prepared <- prepare_form_catalogue_lookups(form_model, configuration, offline = TRUE, catalogues = catalogues)
  station_lookup <- prepared$references[["code_lists/stations/code"]]
  station_rows <- find_matching_row_indices(station_lookup, "OLD-STATION")[[1L]]
  expect_identical(station_lookup$data$code[station_rows], "001")

  catalogues$code_lists$data$observers <- NULL
  expect_error(prepare_form_catalogue_lookups(form_model, configuration, offline = TRUE, catalogues = catalogues),
    "Missing loaded tables in code_lists: observers", fixed = TRUE)
})

test_that("table requirements are grouped by catalogue and deduplicated across lookups", {
  definition <- form_definition(example_model())
  definition$sheets$Metadata$fields$comment$reference <- list(
    catalogue = "code_lists", table = "stations", lookup = "label")
  definition$sheets$Observations$fields$unit$reference <- list(
    catalogue = "registries", table = "stations", lookup = "id")
  model <- as_form_model(definition)
  expect_identical(get_form_catalogue_table_ids(model),
    list(code_lists = list("observers", "stations"), registries = list("contacts", "stations")))
})

test_that("prepared catalogues combine model requirements and round-trip through RDS", {
  root <- withr::local_tempdir()
  configuration <- read_survey_catalogues()
  for (group in names(configuration$catalogues))
    configuration$catalogues[[group]]$source$cache <- file.path(root, group)
  survey <- example_model()
  limited <- form_definition(survey)
  limited$sheets$Observations$fields$station$reference <- NULL
  limited <- as_form_model(limited)
  first <- prepare_form_catalogues(limited, configuration)
  station <- "code_lists/stations/code"
  expect_false(station %in% names(first))

  retrieve <- load_catalogue_tables
  requested <- list()
  local_mocked_bindings(load_catalogue_tables = function(ids, source, offline) {
    requested[[length(requested) + 1L]] <<- ids
    retrieve(ids, source, offline)
  })
  both <- prepare_form_catalogues(list(first = limited, second = survey), configuration)
  expect_length(requested, length(configuration$catalogues))
  expect_equal(sum(unlist(requested) == "stations"), 1L)
  expect_setequal(names(both), names(prepare_form_catalogues(survey, configuration)))
  path <- file.path(root, "catalogues.rds")
  before <- as.numeric(Sys.time())
  expect_identical(write_catalogues(both, path), path)
  saved <- readRDS(path)
  stamp <- attr(saved, "created_at", exact = TRUE)
  expect_match(stamp, "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")
  time <- as.numeric(as.POSIXct(stamp, format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"))
  expect_gte(time, floor(before))
  expect_lte(time, as.numeric(Sys.time()))
  attr(saved, "created_at") <- NULL
  expect_identical(saved, both)
  rows <- find_matching_row_indices(saved[[station]], "OLD-STATION")[[1L]]
  expect_identical(saved[[station]]$data$code[rows], "001")
})

test_that("resolved models retain their lookup settings when catalogue sources change", {
  model <- example_model()
  configuration <- read_survey_catalogues()
  definitions <- configuration
  definitions$catalogues$code_lists$source <- NULL
  resolved <- resolve_form_catalogue_lookups(model, definitions)
  key <- "code_lists/stations/code"
  catalogues <- prepare_form_catalogues(list(resolved, model), configuration)
  expect_identical(find_catalogue_records(catalogues, key, "OLD-STATION")$code, "001")
  expect_identical(nrow(find_catalogue_records(catalogues, key, "missing")), 0L)

  local_mocked_bindings(load_catalogue_tables = function(...) stop("Unexpected retrieval"))
  for (change in list(list(matching = "name"), list(ignore_case = TRUE))) {
    modified <- configuration
    modified$catalogues$code_lists$tables$stations$code[names(change)] <- change
    expect_error(prepare_form_catalogues(list(model, resolved), modified),
      paste0("Catalogue lookup settings differ from the resolved model: ", key), fixed = TRUE)
  }
})

test_that("invalid preparation requests fail before table retrieval", {
  configuration <- read_survey_catalogues()
  model <- example_model()
  resolved <- resolve_form_catalogue_lookups(model, configuration)
  local_mocked_bindings(load_catalogue_tables = function(...) stop("Unexpected retrieval"))
  expect_error(prepare_form_catalogues(list(), configuration), "nonempty list of form models")
  expect_error(prepare_form_catalogues(list(model, "survey"), configuration), "nonempty list of form models")
  expect_error(prepare_form_catalogues(model, configuration, offline = NA), "offline must be TRUE or FALSE")
  expect_error(prepare_form_catalogue_lookups(model, configuration, offline = 1), "offline must be TRUE or FALSE")
  configuration$catalogues$code_lists$tables$stations$code <- NULL
  expect_error(prepare_form_catalogues(resolved, configuration), "Unknown reference lookup: code_lists/stations/code")
})

test_that("resolved models retain their identity and reject a replacement configuration", {
  configuration <- read_survey_catalogues()
  resolved <- resolve_form_catalogue_lookups(example_model(), configuration)
  expect_identical(resolve_form_catalogue_lookups(resolved), resolved)
  configuration$catalogues$code_lists$tables$stations$code$ignore_case <- TRUE
  expect_error(resolve_form_catalogue_lookups(resolved, configuration),
    "Resolve the original model to change lookup configuration", fixed = TRUE)
})

test_that("preparing a form without sources names the required catalogues", {
  configuration <- read_survey_catalogues(sources_path = NULL)
  error <- expect_error(prepare_form_catalogues(example_model(), configuration), "Missing catalogue source:")
  expect_match(conditionMessage(error), "registries", fixed = TRUE)
  expect_match(conditionMessage(error), "code_lists", fixed = TRUE)
})

test_that("name matching on an email field identifies the incompatible binding", {
  model <- definition()
  model$sheets$Metadata$fields$contact_email$reference$lookup <- "name"
  expect_error(resolve_form_catalogue_lookups(as_form_model(model), read_survey_catalogues()),
    "Name matching requires a string field: Metadata.contact_email", fixed = TRUE)
})

test_that("resolving lookup bindings requires a catalogue configuration", {
  model <- example_model()

  expect_error(resolve_form_catalogue_lookups(model),
    "Supply a lookup configuration for unresolved bindings", fixed = TRUE)
  expect_error(resolve_form_catalogue_lookups(model, list()),
    "Expected a reference configuration from read_catalogues_configuration().", fixed = TRUE)
})

test_that("resolved lookups use the catalogue name when no label is supplied", {
  settings <- yaml::read_yaml(file.path(survey_catalogue_directory(), "catalogues-configuration.yaml"))
  settings$catalogues$code_lists$label <- NULL
  configuration <- read_catalogues_configuration(configuration_yaml(settings))

  resolved <- resolve_form_catalogue_lookups(example_model(), configuration)
  station <- attr(resolved, "reference_lookups")[["code_lists/stations/code"]]
  expect_identical(station$catalogue_label, "code_lists")
})
