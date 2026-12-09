test_that("a nonempty string is returned invisibly and without trimming", {
  expect_identical(withVisible(require_nonempty_string(" 001 ", "code")),
    list(value = " 001 ", visible = FALSE))
})

test_that("invalid string arguments identify the offending argument", {
  for (value in list(NULL, "", character(), NA_character_, c("one", "two"), 1L)) {
    expect_error(require_nonempty_string(value, "path"),
      "path must be one nonempty string.", fixed = TRUE)
  }
})

test_that("empty and uniquely named lists are returned invisibly", {
  for (value in list(list(), list(stations = 1L, observers = NULL))) {
    expect_identical(withVisible(require_unique_named_list(value, "tables")),
      list(value = value, visible = FALSE))
  }
})

test_that("invalid named lists identify the offending argument", {
  for (value in list("stations", data.frame(id = 1L), list(1L),
    setNames(list(1L), NA_character_), setNames(list(1L), ""),
    list(stations = 1L, stations = 2L))) {
    expect_error(require_unique_named_list(value, "tables"),
      "tables must be a list with unique nonempty names", fixed = TRUE)
  }
})
