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
