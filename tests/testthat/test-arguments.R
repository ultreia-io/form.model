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
