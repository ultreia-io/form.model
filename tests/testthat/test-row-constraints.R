test_that("optional row constraints retain declarations without requiring fields", {
  d <- definition()
  d$sheets$Equipment$unique_key <- list("label", "serial")
  d$sheets$Equipment$at_least_one <- list(fields = list("label", "serial"), severity = "warning")
  d$sheets$Equipment$fields$label$mandatory <- FALSE
  model <- as_form_model(d)
  expect_identical(get_form_sheets(model)$Equipment$unique_key, list("label", "serial"))
  expect_identical(get_form_sheets(model)$Equipment$at_least_one, d$sheets$Equipment$at_least_one)
  expect_false(get_form_field(model, "Equipment.label")$mandatory)
  expect_identical(get_form_sheets(model)$Equipment$primary_key, list("equipment_id"))
})

test_that("row constraints reject invalid field lists and fixed-cell layouts", {
  for (kind in c("unique_key", "at_least_one")) {
    for (fields in list(list(), list("absent"), list("serial", "serial"), list(42))) {
      d <- definition()
      d$sheets$Equipment[[kind]] <- if (kind == "at_least_one") list(fields = fields) else fields
      expect_false(check_form_model(d)$valid, info = kind)
    }
    d <- definition()
    d$sheets$Metadata[[kind]] <- if (kind == "at_least_one") list(fields = list("comment")) else list("comment")
    expect_bad(d, paste0(".Metadata.", kind), "table layout")
  }
  d <- definition(); d$sheets$Equipment$at_least_one <- list(severity = "warning")
  expect_bad(d, ".at_least_one.fields", "missing required")
  for (severity in c("error", "warning", "info")) {
    d$sheets$Equipment$at_least_one <- list(fields = list("label"), severity = severity)
    expect_true(check_form_model(d)$valid)
  }
  d$sheets$Equipment$at_least_one$severity <- "notice"
  expect_bad(d, ".at_least_one.severity", "unsupported value")
})

test_that("invalid parent keys in YAML identify the child declaration", {
  path <- withr::local_tempfile(fileext = ".yaml")
  header <- c('schema_version: "1.0.0"', 'form: {id: survey, version: "1", kind: workbook}', "sheets:")
  parent <- c("  Trips:", "    layout: {kind: table, start_row: 1}",
    "    primary_key: [year, trip]", "    fields: {year: {type: integer}, trip: {type: integer}}")
  child <- c("  Sets:", "    layout: {kind: table, start_row: 1}",
    "    fields: {year: {type: integer}, trip: {type: integer}}")
  writeLines(c(header, child, "    parent_key: {sheet: Trips}", parent), path)
  expect_error(read_form_model(path), "$.sheets.Sets.parent_key: parent sheet must precede child sheet",
    class = "model_form_error", fixed = TRUE)

  writeLines(c(header, parent, child, "    parent_key: {sheet: Trips, fields: [trip, trip]}"), path)
  expect_error(read_form_model(path), "$.sheets.Sets.parent_key: duplicate parent key fields",
    class = "model_form_error", fixed = TRUE)
})

test_that("primary key diagnostics identify invalid components and fixed-cell declarations", {
  path <- withr::local_tempfile(fileext = ".yaml")
  header <- c('schema_version: "1.0.0"', 'form: {id: survey, version: "1", kind: workbook}',
    "sheets:", "  Trips:")
  table <- c(header, "    layout: {kind: table, start_row: 1}", "    fields: {trip: {type: string}}")
  writeLines(c(table, "    primary_key: [trip, absent]"), path)
  expect_error(read_form_model(path), "$.sheets.Trips.primary_key[2]: unknown field: absent",
    class = "model_form_error", fixed = TRUE)

  writeLines(c(table, "    primary_key: [trip, trip]"), path)
  expect_error(read_form_model(path), "$.sheets.Trips.primary_key[2]: duplicate primary key field: trip",
    class = "model_form_error", fixed = TRUE)

  writeLines(c(header, "    layout: {kind: cells}", "    fields: {trip: {type: string, location: A1}}",
    "    primary_key: [trip]"), path)
  expect_error(read_form_model(path), "$.sheets.Trips.primary_key: primary key requires a table layout",
    class = "model_form_error", fixed = TRUE)
})

test_that("fixed-cell sheets cannot declare parent keys", {
  path <- withr::local_tempfile(fileext = ".yaml")
  writeLines(c('schema_version: "1.0.0"', 'form: {id: survey, version: "1", kind: workbook}',
    "sheets:", "  Trips:", "    layout: {kind: table, start_row: 1}", "    primary_key: [trip]",
    "    fields: {trip: {type: string}}", "  Metadata:", "    layout: {kind: cells}",
    "    parent_key: {sheet: Trips}", "    fields: {trip: {type: string, location: A1}}"), path)
  expect_error(read_form_model(path), "$.sheets.Metadata.parent_key: parent key requires a table layout",
    class = "model_form_error", fixed = TRUE)
})
