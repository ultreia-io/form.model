test_that("case matching, aliases and name fallback retain matching rows", {
  values <- c("Alpha", "ALPHA", "Tony Chemit", "old")
  aliases <- c(previous = "Alpha", old = "Alpha")
  index <- build_lookup_index_with_aliases(values, aliases = aliases, matching = "name")
  expect_identical(find_matching_row_indices(index, c("alpha", "previous", "Chemit Tony", "old", "missing")),
    list(c(1L, 2L), c(1L, 2L), 3L, 4L, integer()))
  strict <- build_lookup_index(values, ignore_case = FALSE)
  expect_identical(find_matching_row_indices(strict, c("alpha", "Alpha")), list(integer(), 1L))
  expect_identical(index$data, values)
})

test_that("text lookup retains leading zeros and missing results", {
  index <- build_lookup_index(c("001", "1", "", "001"))
  expect_identical(find_matching_row_indices(index, list("001", "1", "", NULL, NA, NA_character_)),
    list(c(1L, 4L), 2L, 3L, integer(), integer(), integer()))
})

test_that("lookup inputs must be plain text and searches require an index", {
  expect_error(find_matching_row_indices("A", "A"), "Use build_lookup_index() first", fixed = TRUE)
  expect_error(build_lookup_index(list(list("A"))), "Malformed reference keys")
  expect_error(build_lookup_index(factor("A")), "Malformed reference keys")
  expect_error(find_matching_row_indices(build_lookup_index("A"), list(list("A"))),
    "Malformed submitted reference keys")
})

test_that("lookups reject invalid options and multidimensional values", {
  for (ignore_case in list(1, NA, logical(), c(TRUE, FALSE)))
    expect_error(build_lookup_index("A", ignore_case = ignore_case), "ignore_case must be TRUE or FALSE")
  for (values in list("A", list("A")))
    expect_error(build_lookup_index(values, column = "code"), "column requires a data frame")
  for (values in list(matrix("A"), array("A", c(1, 1, 1)), new.env(parent = emptyenv())))
    expect_error(build_lookup_index(values), "Reference values must be a character vector or list of text values")
})

test_that("empty lookups and empty batches preserve result cardinality", {
  for (values in list(character(), list())) {
    index <- build_lookup_index(values)
    expect_identical(find_matching_row_indices(index, c("A", "A")), list(integer(), integer()))
    expect_identical(find_matching_row_indices(index, character()), list())
  }
  expect_identical(find_matching_row_indices(build_lookup_index("A"), character()), list())
})

test_that("data-frame lookups select the named column and retain original rows", {
  reference_data <- data.frame(code = c("001", "002", "001"), label = c("First", "Second", "Third"))
  reference_lookup <- build_lookup_index(reference_data, column = "code")
  expect_identical(find_matching_row_indices(reference_lookup, c("001", "002", "First")),
    list(c(1L, 3L), 2L, integer()))
  expect_identical(reference_lookup$data, reference_data)
  expect_error(build_lookup_index(reference_data), "Select one existing lookup column")
  expect_error(build_lookup_index(reference_data, column = "missing"), "Select one existing lookup column")
  names(reference_data)[2] <- "code"
  expect_error(build_lookup_index(reference_data, column = "code"), "Select one existing lookup column")
})

test_that("record searches accept a single model preparation and preserve duplicate matches", {
  key <- "code_lists/stations/code"
  data <- data.frame(code = c("001", "002", "001"), name = c("North", "South", "West"))
  indexes <- setNames(list(build_lookup_index(data, "code")), key)
  prepared <- list(model = example_model(), references = indexes)
  expect_identical(find_catalogue_records(prepared, key, "001"), data[c(1L, 3L), , drop = FALSE])
  expect_error(find_catalogue_records(prepared, "unknown", "001"), "Unknown catalogue lookup: unknown")
  expect_error(find_catalogue_records("tables.rds", key, "001"), "catalogues must contain prepared lookups")
})

test_that("saving invalid catalogues preserves an existing RDS", {
  path <- withr::local_tempfile()
  saveRDS("previous", path)
  expect_error(write_catalogues(list(stations = data.frame(code = "001")), path),
    "catalogues must contain prepared lookup indexes")
  expect_identical(readRDS(path), "previous")
})

test_that("a failed catalogue write removes the temporary RDS", {
  directory <- withr::local_tempdir()
  path <- file.path(directory, "catalogues.rds")
  dir.create(path)
  writeLines("keep", file.path(path, "marker"))
  catalogues <- list(stations = build_lookup_index("001"))

  expect_error(suppressWarnings(write_catalogues(catalogues, path)),
    "Cannot save catalogues to", fixed = TRUE)
  expect_identical(readLines(file.path(path, "marker")), "keep")
  expect_identical(list.files(directory, all.files = TRUE, no.. = TRUE), "catalogues.rds")
})
