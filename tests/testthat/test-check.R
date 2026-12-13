test_that("schema rejects missing, unsupported and mistyped properties", {
  d <- definition(); d$extra <- TRUE
  expect_bad(d, "$.extra", "unsupported property")
  d <- definition(); d$form$id <- NULL
  expect_bad(d, "$.form.id", "missing required")
  d <- definition(); d$form["id"] <- list(NULL)
  expect_bad(d, "$.form.id", "expected string")
  d <- definition(); d$form$id <- "bad id"
  expect_bad(d, "$.form.id", "pattern")
  d <- definition(); d$form$title <- "unsupported"
  expect_bad(d, ".title", "unsupported")
  d <- definition(); d$sheets <- stats::setNames(list(), character())
  expect_bad(d, "$.sheets", "at least")
  d <- definition(); d$schema_version <- "2.0.0"
  expect_bad(d, "$.schema_version", "unsupported value")
  d <- definition(); d$sheets[[1]]$fields[[1]]$mandatory <- "true"
  expect_bad(d, ".mandatory", "expected boolean")
  d <- definition(); d$form <- c(d$form, list(id = "duplicate"))
  expect_bad(d, "$.form.id", "duplicate property")
  for (v in list(new.env(), function() 1, as.Date("2026-01-01"), NA, Inf, NaN, c(1, 2))) {
    d <- definition(); d$sheets[[1]]$fields[[1]]$enum <- list(v)
    expect_false(check_form_model(d)$valid)
  }
  d <- definition(); d$sheets[[1]]$fields[[1]]$location <- "A0"
  expect_bad(d, ".location", "pattern")
})

test_that("the schema checks sheet names, form versions, and first data rows", {
  model <- definition()
  model$form$version <- ""
  expect_bad(model, "$.form.version", "must not be empty")

  model <- definition()
  model$sheets$Observations$layout$start_row <- 0L
  expect_bad(model, "$.sheets.Observations.layout.start_row", "must be >= 1")

  model <- definition()
  names(model$sheets)[names(model$sheets) == "Notes"] <- "Notes and comments"
  expect_bad(model, "$.sheets.Notes and comments", "key does not match the required pattern")
})

test_that("model consistency is checked without a top-level catalogue declaration", {
  d <- definition(); d$references <- list()
  expect_bad(d, "$.references", "unsupported property")
  d <- definition(); names(d$sheets)[2] <- "metadata"
  expect_bad(d, "$.sheets", "duplicate workbook")
  d <- definition(); d$sheets[[2]]$fields[[1]]$reference <- list(catalogue = "code_lists", table = "absent", lookup = "code")
  expect_true(check_form_model(d)$valid)
  d <- definition(); d$sheets[[2]]$fields[[4]]$required_field <- "absent"
  expect_bad(d, ".required_field", "unknown field")
  d <- definition(); d$sheets[[2]]$fields[[4]]$required_field <- "unit"
  expect_bad(d, ".required_field", "own mandatory")
})

test_that("model files reject catalogue bindings on non-text fields", {
  path <- withr::local_tempfile(fileext = ".yaml")
  model_yaml <- c(
    'schema_version: "1.0.0"',
    'form: {id: survey, version: "1.0.0", kind: workbook}',
    "sheets:",
    "  Records:",
    "    layout: {kind: table, start_row: 1}",
    "    fields:",
    "      code:",
    "        reference: {catalogue: code_lists, table: stations, lookup: code}"
  )
  for (type in c("string", "email")) {
    writeLines(c(model_yaml, paste0("        type: ", type)), path)
    expect_s3_class(read_form_model(path), "form_model")
  }
  for (type in c("integer", "number", "latitude", "longitude", "boolean", "date", "datetime")) {
    writeLines(c(model_yaml, paste0("        type: ", type)), path)
    expect_error(
      read_form_model(path),
      paste0("$.sheets.Records.fields.code.reference: ",
             "reference requires a string or email field"),
      class = "model_form_error",
      fixed = TRUE
    )
  }
})

test_that("declared constraints are coherent", {
  d <- definition(); d$sheets[[2]]$fields[[2]]$minimum <- 1001
  expect_bad(d, ".minimum", "exceeds maximum")
  d <- definition(); d$sheets[[2]]$fields[[2]]$minimum <- 0.5
  expect_bad(d, ".fields.", "whole numbers")
  d <- definition(); d$sheets[[2]]$fields[[1]]$minimum <- 1
  expect_bad(d, ".fields.", "numeric bounds")
  d <- definition(); d$sheets[[2]]$fields[[2]]$pattern <- "["
  expect_bad(d, ".pattern", "text or temporal")
  expect_bad(d, ".pattern", "invalid PCRE")
  d <- definition(); d$sheets[[2]]$fields[[4]]$enum <- list("cm", "cm")
  expect_bad(d, ".enum", "duplicate enum")
  d <- definition(); d$sheets[[2]]$fields[[2]]$enum <- list(-1, 1001)
  expect_bad(d, ".enum[1]", "below minimum")
  expect_bad(d, ".enum[2]", "above maximum")
  d <- definition(); d$sheets[[1]]$fields[[1]]$enum <- list("bad")
  expect_bad(d, ".enum[1]", "does not match pattern")
})

test_that("maximum_field requires matching numeric field types", {
  d <- definition()
  expect_true(check_form_model(d)$valid)

  d$sheets$Samples$fields$minimum_length$type <- "integer"
  expect_bad(d, ".maximum_field", "expected integer, found number")
  d$sheets$Samples$fields$maximum_length$type <- "latitude"
  expect_bad(d, ".maximum_field", "expected integer, found latitude")

  d$sheets$Samples$fields$minimum_length$type <- "latitude"
  expect_true(check_form_model(d)$valid)
})

test_that("expanded enums preserve the allowed values and explicit case option", {
  d <- definition()
  field <- d$sheets$Observations$fields$unit
  values <- field$enum
  expect_true(length(values) > 0L)
  d$sheets$Observations$fields$unit$enum <- list(values = values)
  model <- as_form_model(d)
  expect_identical(get_form_field(model, "Observations.unit")$enum, values)
  expect_null(get_form_field(model, "Observations.unit")$enum_ignore_case)

  d$sheets$Observations$fields$unit$enum$ignore_case <- FALSE
  model <- as_form_model(d)
  expect_identical(form_definition(model), d)
  expect_identical(get_form_field(model, "Observations.unit")$enum_ignore_case, FALSE)
  expect_identical(get_form_sheets(model)$Observations$fields$unit$enum, values)
})

test_that("expanded enums require valid options and field values", {
  d <- definition()
  d$sheets$Observations$fields$unit$enum <- list(ignore_case = TRUE)
  expect_bad(d, ".enum.values", "missing required property")
  d$sheets$Observations$fields$unit$enum <- list(values = list())
  expect_bad(d, ".enum.values", "requires at least")
  d$sheets$Observations$fields$unit$enum <- list(values = list("cm"), ignore_case = "false")
  expect_bad(d, ".enum.ignore_case", "expected boolean")
  d$sheets$Observations$fields$unit$enum <- list(values = list("cm", 1))
  expect_bad(d, ".enum.values[2]", "value incompatible with string")
  d$sheets$Observations$fields$unit$enum <- list(values = list("cm", "cm"))
  expect_bad(d, ".enum.values[2]", "duplicate enum value")
})

test_that("workbook models allow fixed cells and tabular models require tables", {
  d <- definition()
  expect_true(check_form_model(d)$valid)
  d$form$kind <- NULL
  expect_bad(d, "$.form.kind", "missing required property")

  d$form$kind <- "unknown"
  expect_bad(d, "$.form.kind", "unsupported value")

  d$form$kind <- "tabular"
  expect_bad(d, "$.sheets.Metadata.layout.kind", "tabular models require a table layout")

  d$sheets$Metadata <- NULL
  model <- as_form_model(d)
  expect_identical(get_form_metadata(model)$form$kind, "tabular")
  expect_identical(get_form_sheet_layout(model, "Observations")$start_row, 6L)

  d$sheets$Observations$layout$start_row <- NULL
  expect_bad(d, "$.sheets.Observations.layout.start_row", "table requires start_row")
})

test_that("workbook layout locations and extents are checked", {
  changes <- list(
    list(c("sheets",2,"layout","start_row"), NULL, ".start_row", "requires start_row"),
    list(c("sheets",1,"layout","column_count"), 3L, ".column_count", "unsupported property"),
    list(c("sheets",1,"layout","row_count"), 5L, ".row_count", "unsupported property"),
    list(c("sheets",1,"layout","start_row"), 1L, ".start_row", "requires a table layout"),
    list(c("sheets",2,"layout","header_row"), 6L, ".header_row", "unsupported property"),
    list(c("sheets",2,"layout","row_count"), 1L, ".row_count", "unsupported property"),
    list(c("sheets",1,"fields",1,"location"), NULL, ".location", "requires a location"),
    list(c("sheets",1,"fields",1,"header"), "X", ".header", "unsupported property"),
    list(c("sheets",1,"fields",1,"location"), "C1048577", ".location", "Excel worksheet limits"),
    list(c("sheets",1,"fields",1,"location"), "XFE2", ".location", "Excel worksheet limits"),
    list(c("sheets",1,"fields",2,"location"), "C2", ".location", "duplicate workbook location"),
    list(c("sheets",2,"fields",1,"location"), "A1", ".location", "declared order"),
    list(c("sheets",2,"fields",1,"column"), 1L, ".column", "unsupported property"),
    list(c("sheets",2,"fields",2,"header"), "STATION", ".header", "unsupported property"),
    list(c("sheets",2,"layout","column_count"), length(definition()$sheets[[2]]$fields), ".column_count", "unsupported property")
  )
  set <- function(x, path, value) {
    key <- path[[1]]
    if (grepl("^[0-9]+$", key)) key <- as.integer(key)
    if (length(path) == 1L) x[[key]] <- value else x[[key]] <- set(x[[key]], path[-1], value)
    x
  }
  for (change in changes) expect_bad(set(definition(), change[[1]], change[[2]]), change[[3]], change[[4]])
})

test_that("every declared sheet requires at least one field", {
  d <- definition()
  d$sheets$Empty <- list(layout = list(kind = "cells"),
                         fields = stats::setNames(list(), character()))
  expect_bad(d, "$.sheets.Empty.fields", "sheet must declare at least one field")

  d$sheets$Empty$layout <- list(kind = "table", start_row = 1L)
  expect_bad(d, "$.sheets.Empty.fields", "sheet must declare at least one field")

  d$sheets$Empty <- NULL
  expect_identical(check_form_model(d)$valid, TRUE)
})

test_that("active field uniqueness requires a table layout", {
  d <- definition()
  d$sheets$Metadata$fields$submission$unique <- TRUE
  expect_bad(d, "$.sheets.Metadata.fields.submission.unique", "unique: true requires a table layout")

  d$sheets$Metadata$fields$submission$unique <- FALSE
  d$sheets$Equipment$fields$serial$unique <- TRUE
  expect_identical(get_form_field(as_form_model(d), "Equipment.serial")$unique, TRUE)
})

test_that("temporal field types require valid ISO dates and timestamps", {
  expect_true(form_value_matches_type("2026-02-28", "date"))
  expect_true(form_value_matches_type("2026-02-28T12:01:02Z", "datetime"))
  for (value in c("2026-02-30", "tomorrow", "2026-2-1")) {
    expect_false(form_value_matches_type(value, "date"))
  }
  expect_false(form_value_matches_type("2026-02-28T99:01:02Z", "datetime"))
})

test_that("model files restrict both enum forms to text and numeric field types", {
  path <- withr::local_tempfile(fileext = ".yaml")
  model_yaml <- c(
    'schema_version: "1.0.0"',
    'form: {id: survey, version: "1.0.0", kind: workbook}',
    "sheets:",
    "  Records:",
    "    layout: {kind: table, start_row: 1}",
    "    fields:",
    "      value:"
  )
  accepted <- c(string = "cm", email = "test@example.org", integer = "1", number = "1.5")
  rejected <- c(date = '"2026-02-28"', datetime = '"2026-02-28T12:01:02Z"',
                latitude = "1.5", longitude = "1.5", boolean = "true")
  for (syntax in c("[%s]", "{values: [%s]}")) {
    candidates <- c(accepted, rejected)
    for (type in names(candidates)) {
      writeLines(c(model_yaml, paste0("        type: ", type),
                   paste0("        enum: ", sprintf(syntax, candidates[[type]]))), path)
      if (type %in% names(accepted)) {
        expect_s3_class(read_form_model(path), "form_model")
      } else {
        expect_error(
          read_form_model(path),
          paste0("$.sheets.Records.fields.value.enum: ",
                 "enum requires a string, email, integer or number field"),
          class = "model_form_error",
          fixed = TRUE
        )
      }
    }
  }
})

test_that("compact constraints reject invalid declarations", {
  d <- definition(); d$sheets$Metadata$fields$comment$constraints <- list(mandatory = TRUE)
  expect_bad(d, ".constraints", "unsupported property")
  for (code_list in list("bad id", "", TRUE, 42, list(id = "stations", severity = "notice"))) {
    d <- definition(); d$sheets$Observations$fields$station$reference <- code_list
    expect_false(check_form_model(d)$valid)
  }
  d <- definition(); d$sheets$Observations$fields$station$reference <- list(catalogue = "code_lists", table = "stations")
  expect_bad(d, ".reference.lookup", "missing required property")
})

test_that("locations are single uppercase A1 addresses", {
  for (location in list("", "E0", "E01", "e3", "3E", "E-3", "E3:F4", "$E$3", 3, list(row = 3, column = 5))) {
    d <- definition(); d$sheets$Metadata$fields$submission$location <- location
    expect_false(check_form_model(d)$valid)
  }
  d <- definition(); d$sheets$Metadata$fields$submission$row <- 2L
  expect_bad(d, ".row", "unsupported property")
})

test_that("required_field accepts exactly one local field name", {
  for (value in list(list("length"), list("length", "count"), list(fields = list("length")), "", TRUE)) {
    d <- definition(); d$sheets$Observations$fields$unit$required_field <- value
    expect_false(check_form_model(d)$valid)
  }
})


test_that("cell layouts derive both dimensions from their field addresses", {
  d <- definition()
  d$sheets$Metadata$fields$comment$location <- "C25"
  d$sheets$Metadata$fields$submission$location <- "AA2"
  model <- as_form_model(d)
  expect_identical(form_definition(model)$sheets$Metadata$layout, list(kind = "cells"))
  expect_identical(get_form_sheet_layout(model, "Metadata"),
                   list(kind = "cells", row_count = 25L, column_count = 27L))
  expect_equal(get_form_field(model, "Metadata.comment")$row, 25L)
})

test_that("invalid maximum_field declarations identify the constrained field in YAML", {
  path <- withr::local_tempfile(fileext = ".yaml")
  header <- c('schema_version: "1.0.0"', 'form: {id: survey, version: "1", kind: workbook}',
    "sheets:", "  Records:", "    layout: {kind: table, start_row: 1}", "    fields:",
    "      limit: {type: number}", "      label: {type: string}")
  cases <- c(
    "{type: number, maximum_field: absent}" = "unknown field: absent",
    "{type: number, maximum_field: label}" = "maximum_field must reference a numeric field",
    "{type: number, maximum_field: amount}" = "field cannot be its own maximum_field"
  )
  for (declaration in names(cases)) {
    writeLines(c(header, paste("      amount:", declaration)), path)
    expect_error(read_form_model(path),
      paste("$.sheets.Records.fields.amount.maximum_field:", cases[[declaration]]),
      class = "model_form_error", fixed = TRUE)
  }

  writeLines(c(header, "      amount: {type: string, maximum_field: limit}"), path)
  expect_error(read_form_model(path), "$.sheets.Records.fields.amount.maximum_field: maximum_field requires a numeric field",
    class = "model_form_error", fixed = TRUE)
})

test_that("YAML bounds check companion types, exclusive endpoints and enum values", {
  path <- withr::local_tempfile(fileext = ".yaml")
  model_with <- function(properties) {
    writeLines(c('schema_version: "1.0.0"', 'form: {id: survey, version: "1", kind: workbook}',
      "sheets:", "  Counts:", "    layout: {kind: table, start_row: 1}", "    fields:",
      "      start: {type: integer}", "      length: {type: number}",
      paste0("      end: {type: integer, ", properties, "}")), path)
    read_form_model(path)
  }
  model <- model_with("minimum_field: {field: start, exclusive: true}")
  expect_identical(get_form_field(model, "Counts.end")$minimum_field$field, "start")
  expect_error(model_with("minimum_field: length"), "same type")
  expect_error(model_with("minimum_field: end"), "own minimum_field")
  expect_error(model_with("minimum_field: missing"), "unknown field")
  expect_error(model_with("minimum: {value: 1, exclusive: 'true'}"), "expected boolean")
  expect_error(model_with("maximum: {value: 1.5, exclusive: true}"), "whole numbers")
  expect_error(model_with("minimum: 2, maximum: {value: 2, exclusive: true}"), "equal bounds")
  expect_error(model_with("minimum: {value: 2, exclusive: true}, enum: [2]"), "minimum")
})

test_that("YAML patterns accept a scalar or a mapping with severity", {
  path <- withr::local_tempfile(fileext = ".yaml")
  model_with <- function(properties) {
    writeLines(c('schema_version: "1.0.0"', 'form: {id: survey, version: "1", kind: workbook}',
      "sheets:", "  Records:", "    layout: {kind: table, start_row: 1}", "    fields:",
      paste0("      code: {type: string, ", properties, "}")), path)
    read_form_model(path)
  }

  scalar <- model_with("pattern: '^OBS-[0-9]+$'")
  expect_identical(get_form_field(scalar, "Records.code")$pattern, "^OBS-[0-9]+$")
  for (severity in c("error", "warning", "info")) {
    model <- model_with(paste0("pattern: {value: '^OBS-[0-9]+$', severity: ", severity, "}"))
    expect_identical(get_form_field(model, "Records.code")$pattern,
      list(value = "^OBS-[0-9]+$", severity = severity))
  }
  expect_s3_class(model_with("pattern: {value: '^OBS-[0-9]+$'}"), "form_model")
  expect_error(model_with("pattern: {value: '^OBS-[0-9]+$', severity: notice}"),
    "pattern.severity", fixed = TRUE)
  expect_error(model_with("pattern: {severity: warning}"), "value", fixed = TRUE)
  expect_error(model_with("pattern: {value: '[', severity: warning}"),
    "invalid PCRE regular expression", fixed = TRUE)
  expect_error(model_with("pattern: {value: '^OBS-[0-9]+$', severity: warning}, enum: [invalid]"),
    "value does not match pattern", fixed = TRUE)
})

test_that("enum, bounds and sequence accept valid YAML severities", {
  path <- withr::local_tempfile(fileext = ".yaml")
  header <- c('schema_version: "1.0.0"', 'form: {id: survey, version: "1", kind: workbook}',
    "sheets:", "  Records:", "    layout: {kind: table, start_row: 1}", "    fields:",
    "      group: {type: string}", "      lower: {type: integer}", "      upper: {type: integer}",
    "      metric:", "        type: integer")
  constraints <- c(
    enum = "{values: [2, 4], severity: warning}",
    minimum = "{value: 0, severity: warning}",
    maximum = "{value: 10, exclusive: true, severity: warning}",
    minimum_field = "{field: lower, severity: warning}",
    maximum_field = "{field: upper, exclusive: true, severity: warning}",
    sequence = "{start: 1, group_by: [group], severity: warning}")
  model_with <- function(values) {
    writeLines(c(header, paste0("        ", names(values), ": ", values)), path)
    read_form_model(path)
  }

  field <- get_form_field(model_with(constraints), "Records.metric")
  expect_identical(field$enum, list(2L, 4L))
  expect_identical(field$enum_severity, "warning")
  for (control in setdiff(names(constraints), "enum")) {
    expect_identical(field[[control]]$severity, "warning")
  }

  for (control in names(constraints)) {
    invalid <- constraints
    invalid[[control]] <- sub("warning", "notice", invalid[[control]], fixed = TRUE)
    expect_error(model_with(invalid), paste0(".fields.metric.", control, ".severity"), fixed = TRUE)
  }
})
