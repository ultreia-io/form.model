test_that("a local catalogue snapshot keeps verified table bytes and selected aliases", {
  directory <- withr::local_tempdir()
  source <- create_catalogue_source(system.file(
    "examples", "survey", "catalogues", "target", "code_lists", package = "form.model"
  ), cache = file.path(directory, "cache"))
  catalogue <- load_catalogue_tables("stations", source)
  catalogue$catalogue$csv_path <- file.path("nested", catalogue$catalogue$csv_path)
  snapshot <- file.path(directory, "snapshot")
  saved <- write_catalogue_snapshot(catalogue, snapshot, alias_columns = list(stations = "code"))
  restored <- load_catalogue_tables("stations",
    create_catalogue_source(snapshot, cache = file.path(directory, "restored-cache")))

  expect_identical(unname(saved$paths["stations"]),
    file.path(normalizePath(snapshot, winslash = "/"), "nested", "stations.csv"))
  expect_identical(restored$data, saved$data)
  expect_identical(readBin(saved$paths[["stations"]], "raw", n = file.size(saved$paths[["stations"]])),
    readBin(catalogue$paths[["stations"]], "raw", n = file.size(catalogue$paths[["stations"]])))
  expect_identical(find_matching_row_indices(build_lookup_index(restored$data$stations, "code"),
    "OLD-STATION"), list(1L))

  without_aliases <- write_catalogue_snapshot(catalogue, file.path(directory, "without-aliases"),
    alias_columns = list())
  expect_named(without_aliases$paths, "stations")
  expect_null(attr(without_aliases$data$stations, "reference_aliases", exact = TRUE))
})

test_that("a failed checksum leaves no partial catalogue snapshot", {
  directory <- withr::local_tempdir()
  source <- create_catalogue_source(system.file(
    "examples", "survey", "catalogues", "target", "code_lists", package = "form.model"
  ), cache = file.path(directory, "cache"))
  catalogue <- load_catalogue_tables("stations", source)
  writeLines("changed", catalogue$paths[["stations"]])
  snapshot <- file.path(directory, "snapshot")

  expect_error(write_catalogue_snapshot(catalogue, snapshot), "SHA-256 mismatch")
  expect_false(file.exists(snapshot))
})

test_that("a form snapshot restores the station lookup from local files", {
  directory <- withr::local_tempdir()
  target <- system.file("examples", "survey", "catalogues", "target", package = "form.model")
  file.copy(target, directory, recursive = TRUE)
  source <- file.path(directory, "target")
  configuration <- read_catalogues_configuration(file.path(source, "catalogues-configuration.yaml"),
    sources_path = file.path(source, "catalogues-sources.yaml"))
  model <- example_model()
  prepare_form_catalogue_lookups(model, configuration)
  unlink(source, recursive = TRUE)
  snapshot <- file.path(directory, "snapshot")
  write_form_catalogue_snapshot(model, configuration, snapshot, offline = TRUE)

  settings <- read_catalogues_snapshot_configuration(snapshot)
  expect_true(all(vapply(settings$catalogues, function(group) !group$source$remote, logical(1))))
  station <- prepare_form_catalogue_lookups(model, settings)$references[["code_lists/stations/code"]]
  rows <- find_matching_row_indices(station, c("001", "OLD-STATION"))
  expect_identical(rows, list(1L, 1L))
  expect_identical(station$data$name[rows[[1L]]], "North station")
  expect_error(write_form_catalogue_snapshot(model, configuration, snapshot), "already exists")
})

test_that("a shared snapshot combines different models and rejects incompatible lookups", {
  directory <- withr::local_tempdir()
  target <- system.file("examples", "survey", "catalogues", "target", package = "form.model")
  config <- read_catalogues_configuration(file.path(target, "catalogues-configuration.yaml"),
    sources_path = file.path(target, "catalogues-sources.yaml"))
  survey <- definition()
  observations <- survey
  observations$sheets <- survey$sheets["Observations"]
  metadata <- survey
  metadata$sheets <- survey$sheets["Metadata"]
  models <- lapply(list(observations, metadata), as_form_model)
  output <- file.path(directory, "shared")
  write_form_catalogue_snapshot(models, config, output)
  saved <- read_catalogues_snapshot_configuration(output)
  expect_setequal(names(saved$catalogues), c("code_lists", "registries"))
  for (model in models) {
    local <- prepare_form_catalogue_lookups(model, saved)
    original <- prepare_form_catalogue_lookups(model, config)
    expect_identical(names(local$references), names(original$references))
    expect_identical(lapply(local$references, "[[", "values"),
      lapply(original$references, "[[", "values"))
  }
  station_model <- models[[1]]
  original <- resolve_form_catalogue_lookups(station_model, config)
  config$catalogues$code_lists$tables$stations$code$ignore_case <- TRUE
  conflicting <- resolve_form_catalogue_lookups(station_model, config)
  output <- file.path(directory, "conflict")
  expect_error(write_form_catalogue_snapshot(list(original, conflicting), config, output),
    "Conflicting frozen lookup")
  expect_false(dir.exists(output))
})
