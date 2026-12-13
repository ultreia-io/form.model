# Arguments and diagnostics --------------------------------------------------

#' Signal a model error
#' @param resource Source label.
#' @param path Location within the source.
#' @param message Error message.
#' @param diagnostics Optional definition diagnostics.
#' @return Raises `model_form_error` carrying the supplied context.
#' @keywords internal
abort_model <- function(resource, path, message, diagnostics = NULL) {
  stop(structure(list(message = paste0(resource, ": ", path, ": ", message),
                      call = NULL, resource = resource, path = path,
                      diagnostics = diagnostics),
                 class = c("model_form_error", "error", "condition")))
}

#' Require a nonempty string
#' @param x Value to check; whitespace is not trimmed.
#' @param name Argument name for errors.
#' @return Returns silently on success; raises `model_form_error` otherwise.
#' @keywords internal
check_model_string_argument <- function(x, name) {
  if (!is_nonempty_string(x)) {
    abort_model("<argument>", name, "expected one nonempty string")
  }
}

#' Check a model argument's shape
#' @param model Object passed to an accessor.
#' @return Returns silently for a `form_model` with required top-level properties;
#'   otherwise raises `model_form_error`. Does not recheck the definition.
#' @keywords internal
check_form_model_argument <- function(model) {
  required <- c("schema_version", "form", "sheets")
  if (!inherits(model, "form_model") || !is.list(model) ||
      !all(required %in% names(model))) {
    abort_model("<argument>", "model", "expected a form_model; use as_form_model()")
  }
}

# YAML parsing ---------------------------------------------------------------

#' Read restricted YAML as data
#' @param path UTF-8 YAML file.
#' @return Parsed data: named lists for mappings and unnamed lists for sequences.
#' @details Uses YAML 1.1 types without expression evaluation. Invalid syntax,
#'   non-string keys and parser warnings raise `model_form_error`.
#' @keywords internal
read_yaml_data <- function(path) {
  check_model_string_argument(path, "path")
  if (!file.exists(path) || dir.exists(path)) abort_model(path, "$", "file does not exist or is not a regular file")
  tryCatch({
    text <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    yaml_profile(text, path)
    # Keep sequences as lists and check map key types before string conversion.
    handler_error <- NULL
    handlers <- list(seq = identity, map = function(x) {
      keys <- attr(x, "keys")
      if (!all(vapply(keys, function(k) is.character(k) && length(k) == 1L && !is.na(k), logical(1)))) {
        handler_error <<- "mapping keys must be strings; quote numeric or boolean codes"
        return(x)
      }
      attr(x, "keys") <- NULL
      names(x) <- vapply(keys, identity, character(1))
      x
    })
    result <- withCallingHandlers(yaml::yaml.load(text, as.named.list = FALSE,
      handlers = handlers, eval.expr = FALSE), warning = function(w) stop(conditionMessage(w)))
    if (!is.null(handler_error)) abort_model(path, "$", handler_error)
    result
  }, error = function(e) {
    if (inherits(e, "model_form_error")) stop(e)
    abort_model(path, "$", conditionMessage(e))
  })
}

#' Check restricted YAML syntax
#' @param text YAML source text.
#' @param resource Source label for errors.
#' @details Rejects tags, anchors, aliases, merges, directives and document markers
#'   outside quoted strings, comments and block scalars. Parsing happens separately.
#' @return Returns silently on success; raises `model_form_error` otherwise.
#' @keywords internal
yaml_profile <- function(text, resource) {
  lines <- strsplit(text, "\n", fixed = TRUE)[[1L]]
  quote <- ""
  block <- NULL
  for (i in seq_along(lines)) {
    line <- lines[[i]]
    indent <- nchar(line) - nchar(sub("^ *", "", line))
    if (!is.null(block)) {
      if (!nzchar(trimws(line)) || indent > block) next
      block <- NULL
    }
    chars <- strsplit(line, "", fixed = TRUE)[[1L]]
    visible <- ""
    j <- 1L
    while (j <= length(chars)) {
      ch <- chars[[j]]
      if (nzchar(quote)) {
        if (quote == '"' && ch == "\\") {
          j <- j + 2L
          next
        }
        if (ch == quote) {
          if (quote == "'" && j < length(chars) && chars[[j + 1L]] == "'") {
            j <- j + 2L
            next
          }
          quote <- ""
        }
        visible <- paste0(visible, " ")
      } else if (ch %in% c("'", '"') &&
                 (j == 1L || grepl("[[:space:]:,\\[{?-]$", visible))) {
        quote <- ch
        visible <- paste0(visible, "Q")
      } else {
        if (ch == "#" && (j == 1L || grepl("[[:space:]]$", visible))) break
        visible <- paste0(visible, ch)
      }
      j <- j + 1L
    }
    if (grepl("(^[[:space:]]*([-?][[:space:]]+)?|:[[:space:]]+|[\\[{,][[:space:]]*)[!&*]|(^|[[:space:],{])<<[[:space:]]*:|^%|^---|^\\.\\.\\.", visible)) {
      abort_model(resource, paste0("$ (line ", i, ")"),
                  "YAML tags, anchors, aliases, merges, directives and document markers are unsupported")
    }
    if (grepl("[|>][-+0-9]*[[:space:]]*$", visible)) block <- indent
  }
}

# Schema checks --------------------------------------------------------------

#' Collect schema diagnostics
#' @param x Definition value.
#' @param node Schema node.
#' @param definitions Schema definitions for resolving references.
#' @param path Diagnostic location.
#' @param add Callback receiving `(path, message)`.
#' @return Invisible `NULL`; diagnostics are passed to `add`.
#' @keywords internal
schema_check <- function(x, node, definitions, path, add) {
  while (!is.null(node$ref)) node <- definitions[[node$ref]]
  if (!is.null(node$shorthand) && (!is.list(x) || is.null(names(x)))) {
    return(schema_check(x, node$shorthand, definitions, path, add))
  }
  type <- node$type
  valid <- switch(type,
    mapping = is.list(x) && plain(x) && (!length(x) || !is.null(names(x))),
    sequence = is.list(x) && plain(x) && is.null(names(x)),
    scalar_type(x, type))
  if (!valid) {
    add(path, paste0("expected ", type))
    return(invisible(NULL))
  }
  if (type == "mapping") {
    keys <- names(x)
    for (key in unique(keys[duplicated(keys)])) add(paste0(path, ".", key), "duplicate property")
    if (!is.null(node$values)) {
      if (!is.null(node$min_items) && length(x) < node$min_items) {
        add(path, paste0("requires at least ", node$min_items, " items"))
      }
      for (key in keys) {
        if (!is.null(node$key_pattern) && !grepl(node$key_pattern, key)) {
          add(paste0(path, ".", key), "key does not match the required pattern")
        }
        schema_check(x[[key]], node$values, definitions, paste0(path, ".", key), add)
      }
    } else {
      for (key in setdiff(keys, names(node$properties))) add(paste0(path, ".", key), "unsupported property")
      for (key in setdiff(unlist(node$required), keys)) add(paste0(path, ".", key), "missing required property")
      for (key in intersect(keys, names(node$properties))) {
        schema_check(x[[key]], node$properties[[key]], definitions, paste0(path, ".", key), add)
      }
    }
  } else if (type == "sequence") {
    if (length(x) < node$min_items) add(path, paste0("requires at least ", node$min_items, " items"))
    for (i in seq_along(x)) schema_check(x[[i]], node$items, definitions, paste0(path, "[", i, "]"), add)
  } else {
    if (!is.null(node$enum) && !x %in% unlist(node$enum)) add(path, "unsupported value")
    if (!is.null(node$minimum) && x < node$minimum) add(path, paste0("must be >= ", node$minimum))
    if (!is.null(node$min_length) && nchar(x) < node$min_length) add(path, "must not be empty")
    if (!is.null(node$pattern) && !grepl(node$pattern, x)) add(path, "does not match the required pattern")
  }
  invisible(NULL)
}

#' Check a schema scalar type
#' @param x Value to check without coercion.
#' @param type `string`, `boolean`, `number`, `integer`, or `scalar`.
#' @return Whether `x` is one nonmissing, unclassed value of the requested type.
#'   Numbers must be finite; `scalar` accepts text, logicals and numbers.
#' @keywords internal
scalar_type <- function(x, type) {
  if (!is.atomic(x) || !plain(x) || length(x) != 1L || is.na(x)) return(FALSE)
  switch(type,
    string = is.character(x),
    boolean = is.logical(x),
    number = is.numeric(x) && is.finite(x),
    integer = is.numeric(x) && is.finite(x) && x == floor(x),
    scalar = is.character(x) || is.logical(x) || (is.numeric(x) && is.finite(x)),
    FALSE)
}

#' Check value attributes
#' @param x Any R object.
#' @return Whether attributes are absent or limited to names.
#' @keywords internal
plain <- function(x) all(names(attributes(x)) %in% "names")

# Model consistency ----------------------------------------------------------

#' Collect model consistency diagnostics
#' @param d Definition that has passed schema checking.
#' @param add Callback receiving `(path, message)`.
#' @return Diagnostics for constraints, dependencies and layouts,
#'   passed to `add`.
#' @keywords internal
semantic_check <- function(d, add) {
  sheet_names <- names(d$sheets)
  if (anyDuplicated(tolower(sheet_names))) add("$.sheets", "duplicate workbook sheet names (case insensitive)")
  for (sheet_index in seq_along(d$sheets)) {
    sheet_name <- sheet_names[[sheet_index]]
    sheet <- d$sheets[[sheet_index]]
    layout <- sheet$layout
    table <- layout$kind == "table"
    layout_path <- paste0("$.sheets.", sheet_name, ".layout")
    if (!table && identical(d$form$kind, "tabular")) {
      add(paste0(layout_path, ".kind"), "tabular models require a table layout")
    }
    if (table && is.null(layout$start_row)) add(paste0(layout_path, ".start_row"), "table requires start_row")
    if (!table && !is.null(layout$start_row)) {
      add(paste0(layout_path, ".start_row"), "property requires a table layout")
    }
    locations <- character()
    field_names <- names(sheet$fields)
    if (!length(sheet$fields)) {
      add(paste0("$.sheets.", sheet_name, ".fields"), "sheet must declare at least one field")
    }
    if (!is.null(sheet$primary_key)) {
      key_path <- paste0("$.sheets.", sheet_name, ".primary_key")
      if (!table) add(key_path, "primary key requires a table layout")
      key <- unlist(sheet$primary_key, use.names = FALSE)
      for (i in seq_along(key)) {
        path <- paste0(key_path, "[", i, "]")
        if (!key[[i]] %in% field_names) add(path, paste0("unknown field: ", key[[i]]))
        if (duplicated(key)[[i]]) add(path, paste0("duplicate primary key field: ", key[[i]]))
      }
    }
    for (constraint in c("unique_key", "at_least_one")) {
      declaration <- sheet[[constraint]]
      if (is.null(declaration)) next
      path <- paste0("$.sheets.", sheet_name, ".", constraint)
      if (!table) add(path, paste0(constraint, " requires a table layout"))
      key <- unlist(if (constraint == "at_least_one") declaration$fields else declaration,
                    use.names = FALSE)
      if (anyDuplicated(key)) add(path, paste0("duplicate ", constraint, " fields"))
      for (name in setdiff(key, field_names)) add(path, paste0("unknown field: ", name))
    }
    if (!is.null(sheet$parent_key)) {
      parent <- sheet$parent_key
      path <- paste0("$.sheets.", sheet_name, ".parent_key")
      target <- d$sheets[[parent$sheet]]
      child_fields <- if (is.null(parent$fields)) target$primary_key else parent$fields
      child_key <- unlist(child_fields, use.names = FALSE)
      if (!table) add(path, "parent key requires a table layout")
      if (anyDuplicated(child_key)) add(path, "duplicate parent key fields")
      for (name in setdiff(child_key, field_names)) add(path, paste0("unknown child field: ", name))
      parent_index <- match(parent$sheet, sheet_names)
      if (is.na(parent_index)) {
        add(path, paste0("unknown parent sheet: ", parent$sheet))
      } else {
        if (parent_index >= sheet_index) add(path, "parent sheet must precede child sheet")
        target_key <- unlist(target$primary_key, use.names = FALSE)
        if (!length(target_key)) add(path, "parent sheet must declare a primary key")
        if (length(child_key) != length(target_key)) {
          add(path, "parent key must match the primary key component count")
        } else for (i in seq_along(child_key)) {
          child_field <- sheet$fields[[child_key[[i]]]]
          parent_field <- target$fields[[target_key[[i]]]]
          if (!is.null(child_field) && !is.null(parent_field) &&
              !identical(child_field$type, parent_field$type))
            add(path, "parent key components must have the same types as the parent primary key")
        }
      }
    }
    for (field_index in seq_along(sheet$fields)) {
      field_name <- field_names[[field_index]]
      field <- sheet$fields[[field_index]]
      field_path <- paste0("$.sheets.", sheet_name, ".fields.", field_name)
      constraints <- field
      if (!table && isTRUE(constraints$unique)) {
        add(paste0(field_path, ".unique"), "unique: true requires a table layout")
      }
      if (!is.null(constraints$reference) && !field$type %in% c("string", "email")) {
        add(paste0(field_path, ".reference"), "reference requires a string or email field")
      }
      lower <- field[["minimum"]]
      upper <- field[["maximum"]]
      lower_open <- is.list(lower) && isTRUE(lower$exclusive)
      upper_open <- is.list(upper) && isTRUE(upper$exclusive)
      if (is.list(lower)) lower <- lower$value
      if (is.list(upper)) upper <- upper$value
      numeric_types <- c("integer", "number", "latitude", "longitude")
      if (!is.null(lower) || !is.null(upper)) {
        if (!field$type %in% numeric_types) add(field_path, "numeric bounds require a numeric field")
        if (!is.null(lower) && !is.null(upper)) {
          if (lower > upper) add(paste0(field_path, ".minimum"), "minimum exceeds maximum")
          else if (lower == upper && (lower_open || upper_open))
            add(field_path, "equal bounds must both be inclusive")
        }
        if (field$type == "integer" && any(c(lower, upper) %% 1 != 0))
          add(field_path, "integer bounds must be whole numbers")
      }
      for (kind in intersect(c("minimum_field", "maximum_field"), names(field))) {
        companion <- field[[kind]]
        if (is.list(companion)) companion <- companion$field
        path <- paste0(field_path, ".", kind)
        if (!field$type %in% numeric_types)
          add(path, paste(kind, "requires a numeric field"))
        if (!companion %in% field_names) {
          add(path, paste0("unknown field: ", companion))
        } else {
          bound_type <- sheet$fields[[companion]]$type
          if (!bound_type %in% numeric_types) {
            add(path, paste(kind, "must reference a numeric field"))
          } else if (field$type %in% numeric_types && !identical(field$type, bound_type)) {
            add(path, paste0(kind, " must reference a field of the same type (expected ",
                             field$type, ", found ", bound_type, ")"))
          }
        }
        if (companion == field_name) add(path, paste("field cannot be its own", kind))
      }
      if (!is.null(field$sequence)) {
        path <- paste0(field_path, ".sequence")
        if (!table) add(path, "sequence requires a table layout")
        if (!field$type %in% c("integer", "string"))
          add(path, "sequence requires an integer or string field")
        groups <- unlist(field$sequence$group_by, use.names = FALSE)
        if (anyDuplicated(groups)) add(path, "duplicate sequence grouping fields")
        for (name in setdiff(groups, field_names))
          add(path, paste0("unknown grouping field: ", name))
        if (field_name %in% groups) add(path, "sequence cannot group by itself")
      }
      pattern <- constraints$pattern
      if (is.list(pattern)) pattern <- pattern$value
      pattern_ok <- TRUE
      if (!is.null(pattern)) {
        if (!field$type %in% c("string", "email", "date", "datetime")) {
          add(paste0(field_path, ".pattern"), "pattern requires a text or temporal field")
        }
        pattern_ok <- tryCatch({
          withCallingHandlers(grepl(pattern, "", perl = TRUE),
                              warning = function(w) stop(conditionMessage(w)))
          TRUE
        }, error = function(e) FALSE)
        if (!pattern_ok) add(paste0(field_path, ".pattern"), "invalid PCRE regular expression")
      }
      dependency <- field$required_field
      if (!is.null(dependency)) {
        if (!dependency %in% field_names) {
          add(paste0(field_path, ".required_field"), paste0("unknown field: ", dependency))
        }
        if (dependency == field_name) {
          add(paste0(field_path, ".required_field"), "field cannot condition its own mandatory value")
        }
      }
      enum <- constraints$enum
      if (!is.null(enum) && !field$type %in% c("string", "email", "integer", "number")) {
        add(paste0(field_path, ".enum"), "enum requires a string, email, integer or number field")
        enum <- NULL
      }
      expanded_enum <- !is.null(names(enum))
      values <- if (expanded_enum) enum$values else enum
      enum_path <- paste0(field_path, if (expanded_enum) ".enum.values" else ".enum")
      labels <- if (length(values)) paste0(enum_path, "[", seq_along(values), "]") else character()
      for (j in seq_along(values)) {
        value <- values[[j]]
        if (!form_value_matches_type(value, field$type)) {
          add(labels[[j]], paste0("value incompatible with ", field$type))
          next
        }
        if (is.numeric(value)) {
          if (!is.null(lower) && value < lower) add(labels[[j]], "value below minimum")
          if (lower_open && value == lower) add(labels[[j]], "value equals exclusive minimum")
          if (!is.null(upper) && value > upper) add(labels[[j]], "value above maximum")
          if (upper_open && value == upper) add(labels[[j]], "value equals exclusive maximum")
        }
        if (is.character(value) && !is.null(pattern) && pattern_ok &&
            !grepl(pattern, value, perl = TRUE)) {
          add(labels[[j]], "value does not match pattern")
        }
      }
      equal <- function(x, y) isTRUE(all.equal(x, y, check.attributes = FALSE))
      for (j in seq_along(values)) {
        if (j > 1L && any(vapply(values[seq_len(j - 1L)], equal, logical(1), y = values[[j]]))) {
          add(labels[[j]], "duplicate enum value")
        }
      }
      if (table && !is.null(field$location)) {
        add(paste0(field_path, ".location"), "table fields use their declared order, not fixed locations")
      }
      if (!table && is.null(field$location)) add(paste0(field_path, ".location"), "cell field requires a location")
      if (!table && !is.null(field$location)) {
        cell <- cell_coordinates(field$location)
        if (cell$column > 16384L || cell$row > 1048576L)
          add(paste0(field_path, ".location"), "cell address exceeds Excel worksheet limits")
        if (field$location %in% locations) add(paste0(field_path, ".location"), "duplicate workbook location")
        locations <- c(locations, field$location)
      }
    }
  }
}

# Layout helpers -------------------------------------------------------------

#' Decode a checked cell location
#' @param location Uppercase A1-style address already checked by the schema.
#' @return List with one-based numeric `row` and `column` coordinates.
#' @keywords internal
cell_coordinates <- function(location) {
  letters <- sub("[0-9]+$", "", location)
  list(row = as.numeric(sub("^[A-Z]+", "", location)),
       column = Reduce(function(value, digit) value * 26 + digit,
                       utf8ToInt(letters) - utf8ToInt("A") + 1, init = 0))
}
