test_that("a publication records one UTC timestamp and reads nested tables by ID", {
  directory <- withr::local_tempdir()
  dir.create(file.path(directory, "data"))
  stations <- file.path(directory, "data", "stations.csv")
  writeLines(c("code,name", "001,North station"), stations)
  writeLines(c("code", "A"), file.path(directory, "observers.csv"))
  input <- file.path(directory, "tables.csv")
  writeLines(c("domain,id,csv_path,version,updated_at",
    "survey,stations,data/stations.csv,01,2026-11-03",
    "survey,observers,observers.csv,02,2026-10-21"), input)

  expect_equal(create_catalogue(input), normalizePath(directory, winslash = "/"))
  source <- create_catalogue_source(directory)
  loaded <- load_catalogue_tables(c("stations", "observers"), source)
  expect_identical(loaded$data$stations$code, "001")
  expect_identical(loaded$data$observers$code, "A")
  expect_identical(loaded$catalogue$version, c("01", "02"))
  expect_identical(loaded$catalogue$updated_at, c("2026-11-03", "2026-10-21"))
  expect_identical(unique(loaded$catalogue$published_at), loaded$publication$published_at)
  expect_identical(loaded$publication$sha256, compute_file_sha256(file.path(directory, "catalogue.csv")))
  writeLines(c("code,name", "002,South station"), stations)
  create_catalogue(input)
  expect_identical(load_catalogue_tables("stations", source)$data$stations$code, "002")

  outputs <- file.path(directory, c("catalogue.csv", "catalogue.yaml"))
  before <- vapply(outputs, compute_file_sha256, character(1))
  writeLines(c("domain,id,csv_path,version,updated_at", "survey,stations,../other.csv,01,"), input)
  expect_error(create_catalogue(input), "relative paths")
  expect_identical(vapply(outputs, compute_file_sha256, character(1)), before)
})

test_that("invalid inventories cannot overwrite inputs or claim publication files", {
  directory <- withr::local_tempdir()
  input <- file.path(directory, "tables.csv")
  header <- "domain,id,csv_path,version,updated_at"
  writeLines(header, input)
  expect_error(create_catalogue(input), "at least one table")
  reserved <- file.path(directory, "catalogue.csv")
  writeLines(header, reserved)
  expect_error(create_catalogue(reserved), "Reserve catalogue.csv")
  expect_identical(readLines(reserved), header)

  writeLines(c(header, "survey,stations,catalogue.yaml,1,2026-11-03"), input)
  expect_error(create_catalogue(input), "cannot use a generated catalogue file")
  writeLines(c(header, "survey,stations,tables.csv,1,2026-11-03"), input)
  expect_error(create_catalogue(input), "must identify a data file")
  expect_false(dir.exists(file.path(directory, ".create-catalogue")))
})

test_that("a competing publication keeps its staging directory", {
  directory <- withr::local_tempdir()
  input <- file.path(directory, "tables.csv")
  file.create(input)
  stage <- file.path(directory, ".create-catalogue")
  dir.create(stage)
  writeLines("in progress", file.path(stage, "marker"))
  expect_error(create_catalogue(input), "Cannot stage catalogue publication")
  expect_identical(readLines(file.path(stage, "marker")), "in progress")
})

test_that("failure to publish metadata rolls back new and existing inventories", {
  directory <- withr::local_tempdir()
  input <- file.path(directory, "tables.csv")
  data <- file.path(directory, "stations.csv")
  writeLines(c("domain,id,csv_path,version,updated_at",
    "survey,stations,stations.csv,1,2026-11-03"), input)
  writeLines(c("code", "001"), data)
  outputs <- file.path(directory, c("catalogue.csv", "catalogue.yaml"))
  replace <- replace_cache_file
  fail_publication <- TRUE
  local_mocked_bindings(replace_cache_file = function(from, to) {
    if (fail_publication && identical(basename(to), "catalogue.yaml")) stop("Metadata write failed")
    replace(from, to)
  })

  expect_error(create_catalogue(input), "Metadata write failed")
  expect_false(any(file.exists(outputs)))

  fail_publication <- FALSE
  create_catalogue(input)
  before <- vapply(outputs, compute_file_sha256, character(1))
  writeLines(c("code", "002"), data)
  fail_publication <- TRUE
  expect_error(create_catalogue(input), "Metadata write failed")
  expect_identical(vapply(outputs, compute_file_sha256, character(1)), before)
  expect_false(dir.exists(file.path(directory, ".create-catalogue")))
})

test_that("a custom manifest basename excludes paths and generated filenames", {
  directory <- withr::local_tempdir()
  input <- file.path(directory, "tables.csv")
  header <- "domain,id,csv_path,version,updated_at"
  writeLines(c(header, "survey,stations,survey-catalogue.yaml,1,"), input)

  for (name in c("../catalogue", "catalogue.csv", "catalogue\n", "NUL")) {
    expect_error(create_catalogue(input, manifest_basename = name), "portable file name")
    expect_error(create_catalogue_source(directory, manifest_basename = name), "portable file name")
  }
  expect_error(create_catalogue(input, manifest_basename = "survey-catalogue"),
    "cannot use a generated catalogue file")
  reserved <- file.path(directory, "survey-catalogue.csv")
  writeLines(header, reserved)
  expect_error(create_catalogue(reserved, manifest_basename = "survey-catalogue"),
    "Reserve survey-catalogue.csv")
  expect_identical(readLines(reserved), header)
})

test_that("a custom manifest can be replaced without colliding with its backup", {
  directory <- withr::local_tempdir()
  input <- file.path(directory, "tables.csv")
  stations <- file.path(directory, "stations.csv")
  writeLines(c("domain,id,csv_path,version,updated_at", "survey,stations,stations.csv,1,"), input)
  writeLines(c("code", "001"), stations)
  create_catalogue(input, manifest_basename = "previous")
  writeLines(c("code", "002"), stations)
  create_catalogue(input, manifest_basename = "previous")

  source <- create_catalogue_source(directory, manifest_basename = "previous")
  expect_identical(load_catalogue_tables("stations", source)$data$stations$code, "002")
})

test_that("a supplied alias file is registered with its checksum", {
  directory <- withr::local_tempdir()
  dir.create(file.path(directory, "aliases"))
  aliases_path <- "aliases/stations.csv"
  writeLines(c("table,column,alias,canonical", "stations,code,OLD-001,001"),
    file.path(directory, aliases_path))
  writeLines(c("code", "001"), file.path(directory, "stations.csv"))
  input <- file.path(directory, "tables.csv")
  inventory <- c("domain,id,csv_path,version,updated_at", "survey,stations,stations.csv,1,")
  writeLines(inventory, input)

  create_catalogue(input, aliases_path = aliases_path)
  source <- create_catalogue_source(directory, cache = withr::local_tempdir())
  loaded <- load_catalogue_tables("stations", source)
  entry <- loaded$catalogue[loaded$catalogue$id == "_aliases_", ]
  expect_identical(entry$csv_path, aliases_path)
  expect_identical(entry$domain, "catalogue")
  expect_identical(entry$sha256, compute_file_sha256(file.path(directory, aliases_path)))
  expect_identical(entry$published_at, loaded$publication$published_at)
  expect_identical(find_matching_row_indices(build_lookup_index(loaded$data$stations, "code"), "OLD-001"),
    list(1L))
  expect_identical(readLines(input), inventory)

  writeLines(c(inventory, "catalogue,_aliases_,aliases/stations.csv,,"), input)
  expect_error(create_catalogue(input, aliases_path = aliases_path),
    "Supply aliases_path or an _aliases_ inventory row.", fixed = TRUE)
})
