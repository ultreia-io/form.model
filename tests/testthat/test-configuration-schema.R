test_that("both schemas enforce their declared version", {
  for (schema in list(read_catalogues_configuration_schema, read_catalogues_sources_schema)) {
    expect_identical(schema()$contract_version, "1.0.0")
    expect_identical(schema("1.0.0"), schema())
    expect_error(schema("2.0.0"), "Unsupported schema version", fixed = TRUE)
    expect_error(schema(1), "one nonempty string", fixed = TRUE)
  }
  for (name in c("catalogues-configuration.yaml", "catalogues-sources.yaml")) {
    settings <- yaml::read_yaml(file.path(survey_catalogue_directory(), name))
    read_settings <- if (name == "catalogues-configuration.yaml") {
      read_catalogues_configuration
    } else {
      function(path) read_survey_catalogues(path)
    }
    settings$schema_version <- NULL
    expect_error(read_settings(configuration_yaml(settings)), "missing required property schema_version")
    settings$schema_version <- "2.0.0"
    expect_error(read_settings(configuration_yaml(settings)), "schema_version: unsupported value", fixed = TRUE)
    for (version in list(1, list("1.0.0"), NA_character_)) {
      settings$schema_version <- version
      expect_error(read_settings(configuration_yaml(settings)), "schema_version: expected string", fixed = TRUE)
    }
  }
})

test_that("lookup settings validate their collections and field types", {
  configuration <- yaml::read_yaml(file.path(survey_catalogue_directory(), "catalogues-configuration.yaml"))
  invalid <- configuration
  invalid$catalogues <- unname(invalid$catalogues)
  expect_error(read_catalogues_configuration(configuration_yaml(invalid)), "unique nonempty names")
  invalid$catalogues <- list()
  expect_error(read_catalogues_configuration(configuration_yaml(invalid)), "requires at least 1 items")
  invalid <- configuration
  invalid$catalogues$code_lists$tables <- list()
  expect_error(read_catalogues_configuration(configuration_yaml(invalid)), "requires at least 1 items")
  invalid <- configuration
  invalid$catalogues$code_lists$tables$stations <- list()
  expect_error(read_catalogues_configuration(configuration_yaml(invalid)), "requires at least 1 items")
  invalid <- configuration
  invalid$catalogues$code_lists$tables$stations$code$ignore_case <- "true"
  expect_error(read_catalogues_configuration(configuration_yaml(invalid)), "expected boolean")
  invalid$catalogues$code_lists$tables$stations$code$ignore_case <- TRUE
  invalid$catalogues$code_lists$tables$stations$code$matching <- "approximate"
  expect_error(read_catalogues_configuration(configuration_yaml(invalid)), "unsupported value")
})

test_that("lookup shorthand and partial settings expand to the effective policies", {
  configuration <- list(schema_version = "1.0.0", catalogues = list(example = list(tables = list(
    countries = "code",
    people = list(id = list(), full_name = list(matching = "name"),
                  identifier = list(ignore_case = FALSE)),
    legacy = list(code = list(matching = "exact", ignore_case = TRUE))
  ))))
  defaults <- list(matching = "exact", ignore_case = TRUE)
  tables <- read_catalogues_configuration(configuration_yaml(configuration))$catalogues$example$tables
  expect_identical(tables, list(
    countries = list(code = defaults),
    people = list(id = defaults, full_name = list(matching = "name", ignore_case = TRUE),
                  identifier = list(matching = "exact", ignore_case = FALSE)),
    legacy = list(code = defaults)
  ))

  configuration$catalogues$example$tables$countries <- ""
  expect_error(read_catalogues_configuration(configuration_yaml(configuration)),
               "countries: must not be empty", fixed = TRUE)
  configuration$catalogues$example$tables$countries <- list("code", "name")
  expect_error(read_catalogues_configuration(configuration_yaml(configuration)),
               "countries: expected a mapping", fixed = TRUE)
})

test_that("source settings require a URL and positive connection limits", {
  sources <- list(schema_version = "1.0.0", catalogues = list(code_lists = list(url = "")))
  expect_error(read_survey_catalogues(configuration_yaml(sources)), "url: must not be empty", fixed = TRUE)
  sources$catalogues$code_lists$timeout <- 0
  sources$catalogues$code_lists$url <- "https://example.org/"
  expect_error(read_survey_catalogues(configuration_yaml(sources)), "must be > 0")
  sources$catalogues$code_lists$timeout <- 60
  sources$catalogues$code_lists$max_connections <- 1.5
  expect_error(read_survey_catalogues(configuration_yaml(sources)), "expected integer")
  sources$catalogues$code_lists$max_connections <- 0
  expect_error(read_survey_catalogues(configuration_yaml(sources)), "max_connections: must be >= 1", fixed = TRUE)
  sources$catalogues$code_lists$max_connections <- 1
  expect_identical(read_survey_catalogues(configuration_yaml(sources))$catalogues$code_lists$source$max_connections, 1L)
  sources$catalogues$code_lists$max_connection <- 1
  expect_error(read_survey_catalogues(configuration_yaml(sources)), "unsupported property max_connection")
  sources$catalogues$code_lists <- list(timeout = 1)
  expect_error(read_survey_catalogues(configuration_yaml(sources)), "missing required property url")
})

test_that("the two files prepare references from model bindings", {
  configuration <- read_survey_catalogues()
  cache <- withr::local_tempdir()
  for (catalogue in names(configuration$catalogues)) configuration$catalogues[[catalogue]]$source$cache <- cache
  model <- form.model::read_form_model("examples/survey/form-model.yaml", "form.model")
  original <- model
  prepared <- prepare_form_catalogue_lookups(model, configuration)
  expect_identical(model, original)
  expect_true("registries/contacts/email" %in% names(prepared$references))
  expect_true("001" %in% prepared$references[["code_lists/stations/code"]]$values)
})

test_that("both files are checked before resolving credentials", {
  path <- withr::local_tempfile(fileext = ".yaml")
  writeLines(c('schema_version: "1.0.0"', 'catalogues:', '  registries:',
    '    url: https://example.org/', '    user: reader',
    '    password: !env SCHEMA_MISSING_PASSWORD'), path)
  configuration <- yaml::read_yaml(file.path(survey_catalogue_directory(), "catalogues-configuration.yaml"))
  configuration$catalogues$registries$tables$contacts$email$matching <- "wrong"
  expect_error(read_catalogues_configuration(configuration_yaml(configuration), path), "unsupported value")
  withr::local_envvar(c(SCHEMA_MISSING_PASSWORD = NA))
  expect_error(read_survey_catalogues(path), "missing or empty")
  writeLines(sub("SCHEMA_MISSING_PASSWORD", "invalid-name", readLines(path), fixed = TRUE), path)
  expect_error(read_survey_catalogues(path), "valid environment variable")
})

test_that("relative catalogue and cache paths resolve from the sources YAML", {
  directory <- withr::local_tempdir()
  dir.create(file.path(directory, "code lists"))
  sources <- file.path(directory, "catalogues-sources.yaml")
  yaml::write_yaml(list(schema_version = "1.0.0",
    catalogues = list(code_lists = list(url = "code lists", cache = "code-list-cache"))), sources)
  code_lists <- read_survey_catalogues(sources)$catalogues$code_lists
  expect_identical(code_lists$source$url, normalizePath(file.path(directory, "code lists"), winslash = "/"))
  expect_identical(code_lists$source$cache, file.path(normalizePath(directory, winslash = "/"), "code-list-cache"))
  expect_false(dir.exists(code_lists$source$cache))
})

test_that("separate schemas keep lookups and sources in their respective files", {
  directory <- survey_catalogue_directory()
  configuration_path <- file.path(directory, "catalogues-configuration.yaml")
  sources_path <- file.path(directory, "catalogues-sources.yaml")
  definitions <- read_catalogues_configuration(configuration_path)
  expect_null(definitions$catalogues$registries$source)
  configuration <- read_catalogues_configuration(configuration_path, sources_path)
  expect_identical(configuration$catalogues$registries$tables, definitions$catalogues$registries$tables)
  expect_identical(configuration$catalogues$registries$source$url,
    normalizePath(file.path(directory, "registries"), winslash = "/"))

  configuration <- yaml::read_yaml(configuration_path)
  configuration$catalogues$code_lists$source <- list(url = "https://example.org/")
  expect_error(read_catalogues_configuration(configuration_yaml(configuration)),
    "unsupported property source")
  sources <- yaml::read_yaml(sources_path)
  sources$catalogues$registries$tables <- definitions$catalogues$registries$tables
  expect_error(read_catalogues_configuration(configuration_path, configuration_yaml(sources)),
    "unsupported property tables")
  sources$catalogues$registries$tables <- NULL
  sources$catalogues$unknown <- list(url = "https://example.org/")
  expect_error(read_catalogues_configuration(configuration_path, configuration_yaml(sources)),
    "Unknown catalogue sources: unknown")
})

test_that("snapshot settings freeze lookups and use only portable local sources", {
  survey <- survey_catalogue_directory()
  configuration <- read_catalogues_configuration(file.path(survey, "catalogues-configuration.yaml"),
    file.path(survey, "catalogues-sources.yaml"))
  parent <- withr::local_tempdir()
  directory <- file.path(parent, "original")
  dir.create(file.path(directory, "code_lists"), recursive = TRUE)
  dir.create(file.path(directory, "registries"))
  paths <- write_catalogues_snapshot_configuration(configuration, directory)
  expect_named(paths, c("configuration", "sources"))
  expect_true(all(file.exists(paths)))
  saved <- yaml::read_yaml(paths[["configuration"]])$catalogues
  expect_identical(saved$registries$tables$contacts$email, list(matching = "exact", ignore_case = TRUE))
  expect_identical(saved$registries$tables$contacts$name, list(matching = "name", ignore_case = TRUE))
  expect_identical(saved$code_lists$tables$stations$code, list(matching = "exact", ignore_case = FALSE))
  expect_identical(yaml::read_yaml(paths[["sources"]])$catalogues$registries, list(url = "registries"))
  moved <- file.path(parent, "moved")
  expect_true(file.rename(directory, moved))
  restored <- read_catalogues_snapshot_configuration(moved)
  expect_identical(restored$catalogues$registries$tables, configuration$catalogues$registries$tables)
  expect_identical(restored$catalogues$registries$source$url,
    normalizePath(file.path(moved, "registries"), winslash = "/"))

  source_path <- file.path(moved, basename(paths[["sources"]]))
  sources <- yaml::read_yaml(source_path)
  sources$catalogues$registries$url <- "https://example.org/"
  yaml::write_yaml(sources, source_path)
  expect_error(read_catalogues_snapshot_configuration(moved), "must use a local folder")
  sources$catalogues$registries <- list(url = "registries", cache = "external-cache")
  yaml::write_yaml(sources, source_path)
  expect_error(read_catalogues_snapshot_configuration(moved), "must use a local folder")
  sources$catalogues$registries <- NULL
  yaml::write_yaml(sources, source_path)
  expect_error(read_catalogues_snapshot_configuration(moved), "must cover exactly")
})

test_that("catalogue sources accept local, public HTTPS and private HTTPS locations", {
  path <- withr::local_tempfile(fileext = ".yaml")
  writeLines(c(
    'schema_version: "1.0.0"',
    "catalogues:",
    "  local:",
    "    url: catalogues/code_lists/",
    "  public:",
    "    url: https://catalogues.example.org/code_lists/",
    "  private:",
    "    url: https://catalogues.example.org/registries/",
    "    user: registry-reader",
    "    password: !env REGISTRY_PASSWORD"
  ), path)
  settings <- read_catalogue_yaml(path)
  expect_no_error(check_catalogue_yaml(settings, read_catalogues_sources_schema()))
  expect_named(settings$catalogues, c("local", "public", "private"))
  expect_identical(settings$catalogues$local$url, "catalogues/code_lists/")
  expect_match(settings$catalogues$public$url, "^https://")
  expect_null(settings$catalogues$public$password)
  expect_identical(settings$catalogues$private$url, "https://catalogues.example.org/registries/")
  expect_identical(settings$catalogues$private$user, "registry-reader")
  expect_s3_class(settings$catalogues$private$password, "catalogue_environment_variable")
})
