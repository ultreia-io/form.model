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
