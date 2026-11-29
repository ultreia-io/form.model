configuration_yaml <- function(configuration, envir = parent.frame()) {
  path <- tempfile(fileext = ".yaml")
  yaml::write_yaml(configuration, path)
  withr::defer(unlink(path), envir = envir)
  path
}

example_configuration <- function() {
  yaml::read_yaml(system.file("examples", "survey", "references.yaml", package = "form.model"))
}

test_that("one configuration validates both sources and lookups", {
  configuration <- example_configuration()
  configuration$catalogues$code_lists$source$url <- "https://example.org/"
  configuration$catalogues$registries$source$url <- "https://example.org/"
  path <- configuration_yaml(configuration)
  prepared <- read_reference_configuration(path)
  expect_s3_class(prepared, "reference_configuration")
  expect_s3_class(prepared$catalogues$code_lists$source, "reference_source")
  expect_identical(prepared$catalogues$registries$tables$contacts$name$matching, "name")
  configuration$catalogues$code_lists$tables$stations$code$ignore_case <- "true"
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "expected boolean")
  configuration$catalogues$code_lists$tables$stations$code$ignore_case <- TRUE
  configuration$catalogues$code_lists$tables$stations$code$matching <- "approximate"
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "unsupported value")
  configuration$catalogues$code_lists$tables$stations$code$matching <- "exact"
  configuration$catalogues$code_lists$source$timeout <- 0
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "must be > 0")
  configuration$catalogues$code_lists$source$timeout <- 60
  configuration$catalogues$code_lists$source$max_connections <- 1.5
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "expected integer")
  configuration$catalogues$code_lists$source <- NULL
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "missing required property source")
})

test_that("the schema checks the declared version", {
  configuration <- example_configuration()
  configuration$schema_version <- NULL
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "missing required property schema_version")
  configuration$schema_version <- "2.0.0"
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "schema_version: unsupported value", fixed = TRUE)
  for (version in list(1, list("1.0.0"), NA_character_)) {
    configuration$schema_version <- version
    expect_error(read_reference_configuration(configuration_yaml(configuration)), "schema_version: expected string", fixed = TRUE)
  }
})

test_that("configuration mappings reject empty collections and unknown settings", {
  configuration <- example_configuration()
  configuration$catalogues <- unname(configuration$catalogues)
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "unique nonempty names")
  configuration$catalogues <- list()
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "requires at least 1 items")
  configuration <- example_configuration()
  configuration$catalogues$code_lists$tables <- list()
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "requires at least 1 items")
  configuration <- example_configuration()
  configuration$catalogues$code_lists$tables$stations <- list()
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "requires at least 1 items")
  configuration <- example_configuration()
  configuration$catalogues$code_lists$source$max_connection <- 1
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "unsupported property max_connection")
})

test_that("source settings enforce nonempty text and positive connection limits", {
  configuration <- example_configuration()
  configuration$catalogues$code_lists$source$url <- ""
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "source.url: must not be empty", fixed = TRUE)
  configuration$catalogues$code_lists$source$url <- "https://example.org/"
  configuration$catalogues$registries$source$url <- "https://example.org/"
  configuration$catalogues$code_lists$source$max_connections <- 0
  expect_error(read_reference_configuration(configuration_yaml(configuration)), "max_connections: must be >= 1", fixed = TRUE)
  configuration$catalogues$code_lists$source$max_connections <- 1
  source <- read_reference_configuration(configuration_yaml(configuration))$catalogues$code_lists$source
  expect_identical(source$max_connections, 1L)
})

test_that("the schema loader exposes the supported contract", {
  expect_identical(reference_schema()$contract_version, "1.0.0")
  expect_identical(reference_schema("1.0.0"), reference_schema())
  expect_error(reference_schema("2.0.0"), "Unsupported schema version", fixed = TRUE)
  expect_error(reference_schema(1), "one nonempty string", fixed = TRUE)
})

test_that("examples resolve relative sources and private credentials", {
  directory <- system.file("examples", package = "form.model")
  configuration <- read_reference_configuration(file.path(directory, "survey", "references.yaml"))
  expect_named(configuration$catalogues, c("code_lists", "registries"))
  expect_identical(configuration$catalogues$code_lists$source$url,
    normalizePath(file.path(directory, "survey", "catalogue", "code_lists"), winslash = "/"))
  withr::local_envvar(c(REGISTRY_PASSWORD = "example-test-password"))
  private <- read_reference_configuration(file.path(directory, "references.private.example.yaml"))
  expect_match(unname(private$catalogues$registries$source$headers), "^Basic ")
  expect_false(any(grepl("example-test-password", capture.output(print(private)), fixed = TRUE)))
})

test_that("combined configuration prepares references from model bindings", {
  configuration <- read_reference_configuration(system.file("examples", "survey", "references.yaml",
    package = "form.model"))
  cache <- withr::local_tempdir()
  for (catalogue in names(configuration$catalogues)) configuration$catalogues[[catalogue]]$source$cache <- cache
  model <- form.model::read_form_model("examples/survey/form.yaml", "form.model")
  original <- model
  prepared <- prepare_model_references(model, configuration)
  expect_identical(model, original)
  expect_true("registries/contacts/email" %in% names(prepared$references))
  expect_true("001" %in% prepared$references[["code_lists/stations/code"]]$values)
})

test_that("the entire configuration is checked before resolving credentials", {
  path <- tempfile(fileext = ".yaml")
  withr::defer(unlink(path))
  writeLines(c('schema_version: "1.0.0"', 'catalogues:', '  private:',
    '    source:', '      url: https://example.org/', '      cache: cache',
    '      user: reader', '      password: !env SCHEMA_MISSING_PASSWORD',
    '    tables:', '      contacts:', '        email: {matching: wrong, ignore_case: true}'), path)
  expect_error(read_reference_configuration(path), 'unsupported value')
  writeLines(sub('matching: wrong', 'matching: exact', readLines(path), fixed = TRUE), path)
  withr::local_envvar(c(SCHEMA_MISSING_PASSWORD = NA))
  expect_error(read_reference_configuration(path), 'missing or empty')
  writeLines(sub('SCHEMA_MISSING_PASSWORD', 'invalid-name', readLines(path), fixed = TRUE), path)
  expect_error(read_reference_configuration(path), 'valid environment variable')
})

test_that("each relative source path uses the directory of the file that declares it", {
  directory <- withr::local_tempdir()
  configuration_folder <- file.path(directory, "configuration")
  override_folder <- file.path(directory, "overrides")
  registry_directory <- file.path(configuration_folder, "registries")
  code_list_directory <- file.path(override_folder, "code lists")
  dir.create(registry_directory, recursive = TRUE)
  dir.create(code_list_directory, recursive = TRUE)
  configuration_path <- file.path(configuration_folder, "references.yaml")
  overrides_path <- file.path(override_folder, "sources.yaml")
  configuration <- example_configuration()
  configuration$catalogues$code_lists$source <- list(url = "unused", cache = "code-list-cache")
  configuration$catalogues$registries$source <- list(url = "registries", cache = "unused-cache")
  yaml::write_yaml(configuration, configuration_path)
  yaml::write_yaml(list(code_lists = list(url = "code lists"),
    registries = list(cache = "registry-cache")), overrides_path)

  result <- read_reference_configuration(configuration_path, sources_path = overrides_path)
  code_lists <- result$catalogues$code_lists
  registries <- result$catalogues$registries
  expect_identical(code_lists$source$url, normalizePath(code_list_directory, winslash = "/"))
  expect_identical(registries$source$url, normalizePath(registry_directory, winslash = "/"))
  expect_identical(code_lists$source$cache,
    file.path(normalizePath(configuration_folder, winslash = "/"), "code-list-cache"))
  expect_identical(registries$source$cache,
    file.path(normalizePath(override_folder, winslash = "/"), "registry-cache"))
  expect_false(dir.exists(code_lists$source$cache))
  expect_false(dir.exists(registries$source$cache))
  expect_identical(code_lists$tables, configuration$catalogues$code_lists$tables)
})

test_that("source overrides reject unknown catalogues and changes outside source settings", {
  configuration_path <- configuration_yaml(example_configuration())
  unknown_catalogue <- configuration_yaml(list(other = list(timeout = 1)))
  malformed_source <- configuration_yaml(list(code_lists = c("not", "a", "mapping")))
  mismatched_property <- configuration_yaml(list(code_lists = list(tables = list(stations = "code"))))

  expect_error(read_reference_configuration(configuration_path, sources_path = unknown_catalogue),
    "Source overrides must be keyed by known catalogue names", fixed = TRUE)
  expect_error(read_reference_configuration(configuration_path, sources_path = malformed_source),
    "code_lists: expected source settings with unique names", fixed = TRUE)
  expect_error(read_reference_configuration(configuration_path, sources_path = mismatched_property),
    "unsupported property tables", fixed = TRUE)
})
