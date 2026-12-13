# Load and select form models ------------------------------------------------

#' Locate an installed resource
#' @param path File path relative to the package directory.
#' @param package Installed package name.
#' @return Absolute file path. Missing files and paths escaping the package
#'   raise `model_form_error`.
#' @examples
#' # Locate the installed survey definition.
#' resolve_package_resource_path("examples/survey/form-model.yaml", "form.model")
#' @export
resolve_package_resource_path <- function(path, package) {
  check_model_string_argument(path, "path")
  check_model_string_argument(package, "package")
  if (grepl("^[/\\\\~]|^[A-Za-z]:|(^|[/\\\\])\\.\\.([/\\\\]|$)", path)) {
    abort_model(package, path, "expected a relative path without parent traversal")
  }
  root <- system.file(package = package)
  if (!nzchar(root)) abort_model(package, path, "package is not installed")
  root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  file <- file.path(root, path)
  if (!file.exists(file) || dir.exists(file)) abort_model(package, path, "resource file does not exist")
  file <- normalizePath(file, winslash = "/", mustWork = TRUE)
  if (!startsWith(file, paste0(root, "/"))) abort_model(package, path, "resource escapes package directory")
  file
}

#' Compute the SHA-256 checksum of a file
#' @param path Path to the file.
#' @return A lowercase hexadecimal string representing the SHA-256 of the file bytes.
#' @examples
#' path <- resolve_package_resource_path("examples/survey/form-model.yaml", "form.model")
#' compute_file_sha256(path)
#' @export
compute_file_sha256 <- function(path) {
  require_nonempty_string(path, "path")
  digest::digest(file = path, algo = "sha256")
}

#' Read and check a YAML form model
#' @param path File path, or package-relative path when `package` is supplied.
#' @param package Optional installed package name.
#' @return A checked `form_model` list. Invalid YAML or definitions raise
#'   `model_form_error` with source context and available diagnostics.
#' @details Uses YAML 1.1 types: quote versions and codes; use `true`/`false`
#'   for booleans. Tags, anchors, aliases, merges, directives and document markers
#'   are unsupported. The source path is not stored in the model.
#' @examples
#' # Load the bundled survey model.
#' model_definition <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' # Inspect the model identity and schema version.
#' get_form_metadata(model_definition)
#' @export
read_form_model <- function(path, package = NULL) {
  if (!is.null(package)) path <- resolve_package_resource_path(path, package)
  definition <- read_yaml_data(path)
  as_form_model(definition, normalizePath(path, winslash = "/", mustWork = TRUE))
}

#' Load a model by filename prefix
#' @param name Prefix of `<name>-form.yaml`, starting with a letter and containing
#'   only letters, digits, underscores, dots or hyphens.
#' @param directory Directory containing the file.
#' @return A checked `form_model`; see [`read_form_model()`][form.model::read_form_model] for errors.
#' @examples
#' # Choose a temporary directory for the named model example.
#' model_directory <- tempfile("named-model-")
#' # Create the temporary model directory.
#' dir.create(model_directory)
#' # Copy the survey definition using the named-loader convention.
#' file.copy(resolve_package_resource_path("examples/survey/form-model.yaml", "form.model"),
#'   file.path(model_directory, "survey-form.yaml"))
#' # Load the definition using its filename prefix.
#' load_form_model("survey", model_directory)
#' # Remove the temporary model directory.
#' unlink(model_directory, recursive = TRUE)
#' @export
load_form_model <- function(name, directory) {
  check_model_string_argument(name, "name")
  check_model_string_argument(directory, "directory")
  if (!grepl("^[A-Za-z][A-Za-z0-9_.-]*$", name)) {
    abort_model("<argument>", "name", "expected a model name without a path or file suffix")
  }
  read_form_model(file.path(directory, paste0(name, "-form.yaml")))
}

#' Select an exact model version
#' @param paths Nonempty character vector of YAML file paths.
#' @param id Exact form identifier.
#' @param version Exact form version.
#' @param package Optional installed package containing the relative paths.
#' @return The matching `form_model`. All files are checked; invalid files or
#'   anything other than one match raise `model_form_error`.
#' @examples
#' # Select the survey definition with the exact requested version.
#' select_form_model("examples/survey/form-model.yaml", "survey", "1.0.0",
#'                   package = "form.model")
#' @export
select_form_model <- function(paths, id, version, package = NULL) {
  if (!is.character(paths) || !length(paths) || anyNA(paths) || any(!nzchar(paths))) {
    abort_model("<selection>", "paths", "expected explicit resource paths")
  }
  check_model_string_argument(id, "id")
  check_model_string_argument(version, "version")
  models <- lapply(paths, read_form_model, package = package)
  matches <- vapply(models, function(m) {
    d <- form_definition(m)
    identical(d$form$id, id) && identical(d$form$version, version)
  }, logical(1))
  if (sum(matches) != 1L) {
    abort_model(paste(paths, collapse = ", "), "$",
                paste0("exact selection matched ", sum(matches), " resources for ",
                       id, " / ", version))
  }
  models[[which(matches)]]
}

# Check and construct form models --------------------------------------------

#' Read the model-definition schema
#' @param version Schema version; currently `"1.0.0"`.
#' @return The schema as a nested list. Unsupported versions raise `model_form_error`.
#' @details Uses the package's `form.model/schema/1` dialect, not JSON Schema.
#' @examples
#' # Inspect the supported schema contract version.
#' read_form_schema()$contract_version
#' @export
read_form_schema <- function(version = "1.0.0") {
  check_model_string_argument(version, "version")
  if (!identical(version, "1.0.0")) abort_model("<schema>", "version", "unsupported schema version")
  read_yaml_data(resolve_package_resource_path("schema/form-model-1.0.0.yaml", "form.model"))
}

#' Check a form definition
#' @param definition Named list following [`read_form_schema()`][form.model::read_form_schema]; sequences are unnamed lists.
#' @param resource Source label for diagnostics.
#' @return A `form_model_check` with `valid` and a `diagnostics` data frame
#'   containing `resource`, `path` and `message` columns.
#' @details Checks schema structure, then model consistency if structure passes.
#'   Invalid definitions return diagnostics; invalid arguments raise `model_form_error`.
#'   Submitted data is not checked.
#' @examples
#' # Load the bundled survey model.
#' model_definition <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' # Check the structure and consistency of the definition.
#' check_form_model(form_definition(model_definition))
#' @export
check_form_model <- function(definition, resource = "<list>") {
  check_model_string_argument(resource, "resource")
  diagnostics <- data.frame(resource = character(), path = character(), message = character(), stringsAsFactors = FALSE)
  # Append one finding with the source label captured by this check.
  add <- function(path, message) {
    diagnostics[nrow(diagnostics) + 1L, ] <<- list(resource, path, message)
  }
  schema <- read_form_schema()
  schema_check(definition, schema$definitions[[schema$root]], schema$definitions, "$", add)
  if (!nrow(diagnostics)) semantic_check(definition, add)
  structure(list(valid = nrow(diagnostics) == 0L, diagnostics = diagnostics), class = "form_model_check")
}

#' Construct a checked model
#' @inheritParams check_form_model
#' @return The definition as a `form_model` list, without the source label.
#'   Invalid definitions raise `model_form_error` with diagnostics.
#' @examples
#' # Load the bundled survey model.
#' model_definition <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' # Construct a checked model from the definition.
#' as_form_model(form_definition(model_definition))
#' @export
as_form_model <- function(definition, resource = "<list>") {
  result <- check_form_model(definition, resource)
  if (!result$valid) {
    first <- result$diagnostics[1L, ]
    abort_model(resource, first$path, first$message, result$diagnostics)
  }
  structure(definition, class = "form_model")
}

#' Check a scalar against a form field type
#'
#' Share field-type checks between model definitions and validation consumers.
#' Requiredness and other field constraints are handled by the caller.
#' @param x Scalar value to check, without coercion.
#' @param type One of `string`, `email`, `integer`, `number`, `boolean`,
#'   `latitude`, `longitude`, `date`, or `datetime`.
#' @return One logical value; `FALSE` for missing or incompatible values,
#'   unsupported types, or classed values such as factors, `Date`, and `POSIXct`.
#' @details Dates require `YYYY-MM-DD`; datetimes require `YYYY-MM-DDTHH:MM:SSZ`.
#'   Both must parse and format back to the identical string, using UTC for
#'   datetimes. Emails require nonempty local and domain parts, a domain dot,
#'   and no whitespace or additional at signs. Mailbox existence is not checked.
#'   Numeric values must be finite; integers must have no fractional part.
#'   Coordinates are decimal degrees: latitude is in `[-90, 90]` and longitude
#'   in `[-180, 180]`, including both endpoints. Numeric text is not coerced.
#' @examples
#' # Check whether the value matches the email type.
#' form_value_matches_type("contact@example.org", "email")
#' # Check whether the value matches the datetime type.
#' form_value_matches_type("2026-10-18T12:00:00Z", "datetime")
#' @export
form_value_matches_type <- function(x, type) {
  if (!scalar_type(type, "string") ||
      !type %in% c("string", "email", "integer", "number", "latitude", "longitude", "boolean", "date", "datetime")) return(FALSE)
  if (type == "latitude") return(scalar_type(x, "number") && x >= -90 && x <= 90)
  if (type == "longitude") return(scalar_type(x, "number") && x >= -180 && x <= 180)
  if (type == "email") return(scalar_type(x, "string") && grepl("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$", x, perl = TRUE))
  if (type %in% c("date", "datetime")) {
    if (!scalar_type(x, "string")) return(FALSE)
    pattern <- if (type == "date") "^[0-9]{4}-[0-9]{2}-[0-9]{2}$" else
      "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$"
    if (!grepl(pattern, x)) return(FALSE)
    parsed <- if (type == "date") as.Date(x, format = "%Y-%m-%d") else
      as.POSIXct(strptime(x, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"))
    if (is.na(parsed)) return(FALSE)
    fmt <- if (type == "date") "%Y-%m-%d" else "%Y-%m-%dT%H:%M:%SZ"
    return(identical(format(parsed, fmt, tz = "UTC"), x))
  }
  scalar_type(x, type)
}

# Inspect form models --------------------------------------------------------

#' Get the complete definition
#' @param model A checked `form_model` from [`read_form_model()`][form.model::read_form_model] or [`as_form_model()`][form.model::as_form_model].
#' @return An ordinary definition with `schema_version`, `form` and `sheets`.
#' @details Accessors preserve declaration order and do not revalidate models.
#'   Treat checked models as read-only. Invalid model arguments raise `model_form_error`.
#' @examples
#' # Load the bundled survey model.
#' model_definition <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' # Inspect the declared form identity.
#' form_definition(model_definition)$form
#' @export
form_definition <- function(model) {
  check_form_model_argument(model)
  definition <- unclass(model)
  attributes(definition) <- list(names = names(definition))
  definition
}

#' Get form identity and versions
#' @inheritParams form_definition
#' @return A list with the declared `form` and `schema_version`.
#' @examples
#' # Load the bundled survey model.
#' model_definition <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' # Inspect the model identity and schema version.
#' get_form_metadata(model_definition)
#' @export
get_form_metadata <- function(model) {
  d <- form_definition(model)
  d[c("form", "schema_version")]
}

#' Get sheet definitions
#' @inheritParams form_definition
#' @return Sheets in declaration order, named by worksheet, each with `fields` and `layout`.
#' @details Table layouts include `column_count` derived from the ordered fields.
#'   Fixed-cell layouts report `row_count` and `column_count` from the last
#'   declared row and column.
#'   An optional `primary_key` preserves the declared sequence of local field names.
#'   Key components must be filled and their combination must identify one row;
#'   this package checks the declaration, not submitted values.
#'   A `parent_key` without `fields` uses the parent sheet's primary key field
#'   names, in the same order.
#'   `unique_key` preserves an ordered key whose complete values must be unique.
#'   `at_least_one` preserves selected fields and optional severity (default error);
#'   populated rows must supply at least one selected value.
#'   A field's `enum` contains its allowed values. The field includes
#'   `enum_ignore_case` and `enum_severity` when the model explicitly sets
#'   those options. By default, text comparisons ignore case and violations
#'   have error severity.
#'   Use [`form_definition()`][form.model::form_definition] for the original declarations.
#' @examples
#' # Load the bundled survey model.
#' model_definition <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' # List the worksheet names in workbook order.
#' names(get_form_sheets(model_definition))
#' @export
get_form_sheets <- function(model) {
  sheets <- form_definition(model)$sheets
  for (name in names(sheets)) {
    fields <- sheets[[name]]$fields
    sheets[[name]]$fields <- lapply(fields, function(field) {
      enum <- field$enum
      if (!is.null(names(enum))) {
        field$enum <- enum$values
        field$enum_ignore_case <- enum$ignore_case
        field$enum_severity <- enum$severity
      }
      field
    })
    if (sheets[[name]]$layout$kind == "table") {
      sheets[[name]]$layout$column_count <- length(fields)
    } else {
      positions <- lapply(fields, function(field) cell_coordinates(field$location))
      sheets[[name]]$layout$row_count <- as.integer(max(c(0, vapply(positions, `[[`, numeric(1), "row"))))
      sheets[[name]]$layout$column_count <- as.integer(max(c(0, vapply(positions, `[[`, numeric(1), "column"))))
    }
    parent <- sheets[[name]]$parent_key
    if (!is.null(parent) && is.null(parent$fields)) {
      sheets[[name]]$parent_key$fields <- sheets[[parent$sheet]]$primary_key
    }
  }
  sheets
}

#' Get a sheet layout
#' @inheritParams form_definition
#' @param id Exact worksheet name.
#' @return The effective layout (`cells` or `table`), with dimensions derived
#'   from the fields as in [get_form_sheets()]. Unknown sheets raise
#'   `model_form_error`.
#' @examples
#' # Load the bundled survey model.
#' model_definition <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' # Inspect the observation table layout.
#' get_form_sheet_layout(model_definition, "Observations")
#' @export
get_form_sheet_layout <- function(model, id) {
  check_model_string_argument(id, "id")
  sheets <- get_form_sheets(model)
  if (!id %in% names(sheets)) abort_model("<model>", "sheets", paste0("unknown sheet: ", id))
  sheets[[id]]$layout
}

#' Get the minimum worksheet dimensions described by a model
#' @inheritParams get_form_sheet_layout
#' @return A list with `row_count` and `column_count`. For a fixed-cell sheet,
#'   they are the highest declared row and column.
#'   For a table, `column_count` is the number of fields and `row_count` is `NULL`.
#' @details These dimensions describe the declared layout. Unknown worksheets
#'   raise a `model_form_error`.
#' @seealso [get_form_sheet_layout()]
#' @examples
#' model <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' get_minimum_sheet_dimensions(model, "Metadata")
#' @export
get_minimum_sheet_dimensions <- function(model, id) {
  layout <- get_form_sheet_layout(model, id)
  list(row_count = layout$row_count, column_count = layout$column_count)
}

#' Get fields in declaration order
#' @inheritParams form_definition
#' @param sheet Exact worksheet name, or `NULL` for all sheets.
#' @return Field definitions named `<sheet>.<field>`. Unknown sheets raise `model_form_error`.
#' @details Adds field IDs, names, sheet names and numeric coordinates.
#'   Omitted `mandatory` becomes `FALSE`; reference severity defaults to `"error"`.
#'   Use [`form_definition()`][form.model::form_definition] for the original declarations.
#' @examples
#' # Load the bundled survey model.
#' model_definition <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' # Inspect the observation fields in workbook column order.
#' get_form_fields(model_definition, sheet = "Observations")
#' @export
get_form_fields <- function(model, sheet = NULL) {
  sheets <- get_form_sheets(model)
  if (!is.null(sheet)) {
    check_model_string_argument(sheet, "sheet")
    if (!sheet %in% names(sheets)) abort_model("<model>", "sheets", paste0("unknown sheet: ", sheet))
    sheets <- sheets[sheet]
  }
  result <- list()
  for (sheet_name in names(sheets)) {
    definition <- sheets[[sheet_name]]
    for (i in seq_along(definition$fields)) {
      local_name <- names(definition$fields)[[i]]
      field <- definition$fields[[i]]
      field$id <- paste(sheet_name, local_name, sep = ".")
      field$name <- local_name
      field$sheet <- sheet_name
      field$mandatory <- isTRUE(field$mandatory)
      if (definition$layout$kind == "table") field$column <- i else {
        cell <- cell_coordinates(field$location)
        field$row <- cell$row
        field$column <- cell$column
      }
      if (!is.null(field$reference) && is.null(field$reference$severity))
        field$reference$severity <- "error"
      result[[field$id]] <- field
    }
  }
  result
}

#' Get one field
#' @inheritParams form_definition
#' @param id Exact `<sheet>.<field>` identifier.
#' @return One definition as returned by [`get_form_fields()`][form.model::get_form_fields]. Unknown IDs raise `model_form_error`.
#' @examples
#' # Load the bundled survey model.
#' model_definition <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' # Inspect the allowed values for the observation unit.
#' get_form_field(model_definition, "Observations.unit")$enum
#' @export
get_form_field <- function(model, id) {
  check_model_string_argument(id, "id")
  fields <- get_form_fields(model)
  if (!id %in% names(fields)) abort_model("<model>", "fields", paste0("unknown field: ", id))
  fields[[id]]
}

#' Get catalogue table IDs used by a form model
#' @inheritParams form_definition
#' @return A list named by catalogue. Each entry is an unnamed list of unique
#'   table IDs used by the model's field bindings. Names and IDs are sorted.
#'   Models without bindings return an empty list.
#' @details The table IDs come from each field's `reference` property.
#' @examples
#' # Load the bundled survey model.
#' model_definition <- read_form_model("examples/survey/form-model.yaml", "form.model")
#' # Inspect the catalogue and table requirements.
#' get_form_catalogue_table_ids(model_definition)
#' @export
get_form_catalogue_table_ids <- function(model) {
  tables <- list()
  for (sheet in form_definition(model)$sheets) {
    for (field in sheet$fields) {
      binding <- field$reference
      if (is.null(binding)) next
      catalogue <- binding$catalogue
      tables[[catalogue]] <- c(tables[[catalogue]], binding$table)
    }
  }
  if (!length(tables)) return(tables)
  lapply(tables[sort(names(tables), method = "radix")], function(ids) {
    as.list(sort(unique(ids), method = "radix"))
  })
}

# Print methods --------------------------------------------------------------

#' Print a model summary
#' @param x A checked `form_model`.
#' @param ... Unused.
#' @return `x`, invisibly; prints identity, versions, and field and sheet counts.
#' @export
print.form_model <- function(x, ...) {
  d <- form_definition(x)
  cat("<form_model> ", d$form$id, " @ ", d$form$version,
      " (schema ", d$schema_version, ")\n", sep = "")
  cat(length(get_form_fields(x)), "fields;", length(d$sheets), "sheets\n")
  invisible(x)
}

#' Print definition check results
#' @param x A `form_model_check` from [`check_form_model()`][form.model::check_form_model].
#' @param ... Unused.
#' @return `x`, invisibly; prints validity and any diagnostics.
#' @export
print.form_model_check <- function(x, ...) {
  cat("<form_model_check> ", if (x$valid) "valid" else "invalid", "\n", sep = "")
  if (nrow(x$diagnostics)) print(x$diagnostics, row.names = FALSE)
  invisible(x)
}
