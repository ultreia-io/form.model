#' Create a catalogue from a table inventory
#'
#' @param tables_path Path to a UTF-8 CSV with one row per table and five
#'   columns: `domain`, `id`, `csv_path`, `version` and `updated_at`.
#'   Table paths are relative to the directory containing this file.
#' @inheritParams create_catalogue_source
#' @param aliases_path Optional path to a CSV with columns `table`, `column`,
#'   `alias` and `canonical`. The path is relative to the directory containing
#'   `tables_path`.
#' @return The catalogue directory, invisibly. Pass it to
#'   [create_catalogue_source()] to read the tables with [load_catalogue_tables()].
#' @details Writes or replaces the CSV and YAML manifest files beside the input
#'   inventory. Both record the same UTC publication time. The CSV records
#'   each table's SHA-256 checksum. The YAML records the checksum of the
#'   generated CSV. Table versions and update dates come from the input.
#'   When `aliases_path` is supplied, the function adds the reserved
#'   `_aliases_` entry with its checksum. An inventory can also declare an
#'   `_aliases_` row with domain `catalogue` when `aliases_path` is omitted.
#' @examples
#' directory <- tempfile()
#' dir.create(directory)
#' writeLines(c("code,name", "001,North station"), file.path(directory, "stations.csv"))
#' tables_path <- file.path(directory, "tables.csv")
#' writeLines(c("domain,id,csv_path,version,updated_at",
#'              "survey,stations,stations.csv,1.0.0,2026-11-03"), tables_path)
#' create_catalogue(tables_path)
#' unlink(directory, recursive = TRUE)
#' @export
create_catalogue <- function(tables_path, manifest_basename = "catalogue", aliases_path = NULL) {
  require_nonempty_string(tables_path, "tables_path")
  check_manifest_basename(manifest_basename)
  tables_path <- normalizePath(tables_path, winslash = "/", mustWork = TRUE)
  directory <- dirname(tables_path)
  filenames <- paste0(manifest_basename, c(".csv", ".yaml"))
  outputs <- file.path(directory, filenames)
  if (tolower(basename(tables_path)) %in% tolower(filenames) || any(dir.exists(outputs)))
    stop("Reserve ", filenames[1L], " and ", filenames[2L], " for the generated files.",
         call. = FALSE)

  stage <- file.path(directory, ".create-catalogue")
  if (!dir.create(stage, showWarnings = FALSE))
    stop("Cannot stage catalogue publication in ", stage, call. = FALSE)
  on.exit(unlink(stage, recursive = TRUE), add = TRUE)

  tables <- read_catalogue_csv(tables_path)
  columns <- c("domain", "id", "csv_path", "version", "updated_at")
  if (!setequal(names(tables), columns) || !nrow(tables))
    stop("Supply at least one table with columns: ", paste(columns, collapse = ", "), call. = FALSE)
  tables <- tables[columns]
  if (!is.null(aliases_path)) {
    require_nonempty_string(aliases_path, "aliases_path")
    if ("_aliases_" %in% tables$id)
      stop("Supply aliases_path or an _aliases_ inventory row.", call. = FALSE)
    tables <- rbind(tables, data.frame(
      domain = "catalogue", id = "_aliases_", csv_path = aliases_path,
      version = "", updated_at = ""
    ))
  }
  check_catalogue_relative_paths(tables$csv_path)
  if (any(tolower(tables$csv_path) %in% tolower(filenames)))
    stop("A table cannot use a generated catalogue file.", call. = FALSE)
  paths <- normalizePath(file.path(directory, tables$csv_path), winslash = "/", mustWork = TRUE)
  if (any(!startsWith(paths, paste0(sub("/$", "", directory), "/"))) ||
      any(paths %in% c(outputs, tables_path)) || any(dir.exists(paths)))
    stop("Each csv_path must identify a data file inside the catalogue directory.", call. = FALSE)
  tables$published_at <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  tables$sha256 <- vapply(paths, compute_file_sha256, character(1), USE.NAMES = FALSE)
  validate_catalogue_manifest(tables)

  staged <- file.path(stage, basename(outputs))
  utils::write.csv(tables, staged[1L], row.names = FALSE, fileEncoding = "UTF-8")
  writeLines(c(sprintf('published_at: "%s"', tables$published_at[1L]),
               sprintf('sha256: "%s"', compute_file_sha256(staged[1L]))), staged[2L])

  previous <- tempfile("previous-", tmpdir = stage)
  had_manifest <- file.exists(outputs[1L])
  if (had_manifest && !file.copy(outputs[1L], previous))
    stop("Cannot preserve the previous catalogue inventory.", call. = FALSE)
  replace_cache_file(staged[1L], outputs[1L])
  tryCatch(replace_cache_file(staged[2L], outputs[2L]), error = function(e) {
    if (had_manifest) replace_cache_file(previous, outputs[1L]) else unlink(outputs[1L])
    stop(e)
  })
  invisible(directory)
}
