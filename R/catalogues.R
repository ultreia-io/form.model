# Configuration and sources --------------------------------------------------

#' Catalogue configuration objects
#'
#' An S3 `catalogue_configuration` is a named list describing reference catalogues and their lookup policies.
#'
#' @section Construction:
#' Use [read_catalogues_configuration()] to read and validate catalogue lookup settings
#' and their sources.
#'
#' Relative paths and environment variables are resolved before the object is returned.
#'
#' No catalogue data is downloaded at this stage.
#'
#' @section Structure:
#' - `schema_version`: the reference-configuration format version.
#' - `catalogues`: a named list of catalogue definitions.
#' - Each catalogue contains a `tables` list and, when loaded with its source settings,
#'   a `source` object of class [catalogue_source-class].
#' - `tables` maps table IDs to named lookup columns and their `matching` and `ignore_case` settings.
#' - A catalogue may also retain its optional `label`.
#'
#' @section Use:
#' Pass the object to [resolve_form_catalogue_lookups()] or [prepare_form_catalogue_lookups()] for form-model references.
#'
#' Named lists of these objects supply the catalogues used by [prepare_catalogue_mapping()].
#'
#' Sources can contain authentication headers in memory; do not serialize a configuration containing credentials.
#'
#' There are no class-specific S3 methods.
#'
#' @seealso [read_catalogues_configuration()], [catalogue_source-class], [mapping_configuration-class]
#' @name catalogue_configuration-class
NULL

#' Catalogue source objects
#'
#' An S3 `catalogue_source` is a list describing how to retrieve and cache one reference catalogue.
#'
#' @section Construction:
#' Use [create_catalogue_source()] directly, or load source settings with [read_catalogues_configuration()].
#'
#' Construction validates the settings but does not download files or create the cache directory.
#'
#' @section Structure:
#' - `url`: a normalized local directory or HTTP(S) base URL.
#' - `cache`: the configured cache root; retrieval uses source-specific subdirectories beneath it.
#' - `remote`: whether the source uses HTTP(S).
#' - `headers`: `NULL`, named HTTP headers, or a function supplying headers for each request.
#' - `timeout`: the positive request timeout in seconds.
#' - `max_connections`: the positive integer limit for simultaneous CSV downloads.
#'
#' @section Cache lifetime:
#' The default cache is a new path in the current R session's temporary directory.
#'
#' An explicitly configured cache path can be reused across sessions.
#'
#' Authentication headers remain in memory and are not written to the cache.
#'
#' @section Use and methods:
#' Pass the object to [read_catalogue_manifest()] or [load_catalogue_tables()].
#'
#' The registered `print.catalogue_source()` method displays the source URL and cache path without printing headers.
#'
#' This is the only package-defined S3 method for this class.
#'
#' @seealso [create_catalogue_source()], [print.catalogue_source()], [catalogue_configuration-class]
#' @name catalogue_source-class
NULL

#' Read the catalogue configuration schema
#' @param version Schema version.
#' @return The schema for catalogue names, tables and lookup settings.
#' @export
read_catalogues_configuration_schema <- function(version = "1.0.0") {
  read_catalogue_schema("catalogues-configuration", version)
}

#' Read the catalogue sources schema
#' @inheritParams read_catalogues_configuration_schema
#' @return The schema for catalogue URLs, cache paths and authentication.
#' @export
read_catalogues_sources_schema <- function(version = "1.0.0") {
  read_catalogue_schema("catalogues-sources", version)
}

#' Read catalogue lookup settings and their sources
#' @param path Path to the catalogue configuration YAML.
#' @param sources_path Optional path to the catalogue sources YAML. Relative
#'   source and cache paths resolve from this file.
#' @param prompt Request missing environment values through a secure prompt? Defaults to FALSE.
#' @return A [catalogue_configuration-class] object. Catalogue tables are retrieved
#'   separately. Without a sources file, the object contains only lookup settings.
#' @details A table can name a single lookup column directly, such as
#'   `stations: code`. A mapping of column names supports overrides and multiple
#'   lookups. Each lookup defaults to `matching: exact` and `ignore_case: true`.
#'   The returned configuration contains the effective settings for each lookup.
#'
#'   Use `!env VARIABLE` to supply environment values in the sources file.
#'   A nonempty environment variable takes precedence over a previously entered
#'   value. With `prompt = TRUE`, askpass requests any value still missing.
#'   Entered values are kept in memory by variable name for the current session.
#'   With `prompt = FALSE`, a missing value raises an error.
#' @examples
#' survey <- system.file("examples", "survey", "catalogues", "target", package = "form.model")
#' configuration <- read_catalogues_configuration(
#'   file.path(survey, "catalogues-configuration.yaml"),
#'   sources_path = file.path(survey, "catalogues-sources.yaml"))
#' names(configuration$catalogues)
#' @export
read_catalogues_configuration <- function(path, sources_path = NULL, prompt = FALSE) {
  require_nonempty_string(path, "path")
  if (!is.logical(prompt) || length(prompt) != 1L || is.na(prompt))
    stop("prompt must be TRUE or FALSE.", call. = FALSE)
  configuration <- normalize_catalogues_configuration(read_catalogue_yaml(path))
  if (!is.null(sources_path)) {
    require_nonempty_string(sources_path, "sources_path")
    sources <- read_catalogue_yaml(sources_path)
    check_catalogue_yaml(sources, read_catalogues_sources_schema())
    unknown <- setdiff(names(sources$catalogues), names(configuration$catalogues))
    if (length(unknown))
      stop("Unknown catalogue sources: ", paste(unknown, collapse = ", "), call. = FALSE)
    directory <- dirname(normalizePath(sources_path, winslash = "/", mustWork = TRUE))
    for (name in names(sources$catalogues)) {
      configuration$catalogues[[name]]$source <- resolve_catalogue_source_settings(
        sources$catalogues[[name]], prompt, directory)
    }
  }
  structure(configuration, class = "catalogue_configuration")
}

#' Read the catalogue configuration saved in a snapshot
#' @param directory Directory containing the snapshot YAML files and local catalogues.
#' @return A [catalogue_configuration-class] object with local sources.
#' @export
read_catalogues_snapshot_configuration <- function(directory) {
  require_nonempty_string(directory, "directory")
  directory <- normalizePath(directory, winslash = "/", mustWork = TRUE)
  configuration <- read_catalogues_configuration(file.path(directory, "catalogues-configuration-snapshot.yaml"))
  sources <- read_catalogue_yaml(file.path(directory, "catalogues-sources-snapshot.yaml"))
  check_catalogue_yaml(sources, read_catalogues_sources_schema())
  groups <- names(configuration$catalogues)
  if (!setequal(groups, names(sources$catalogues)))
    stop("Snapshot sources must cover exactly the saved catalogues.", call. = FALSE)
  for (name in groups) {
    settings <- sources$catalogues[[name]]
    url <- settings$url
    if (!identical(names(settings), "url") || inherits(url, "catalogue_environment_variable") ||
        grepl("^[/~]|[:\\\\]", url))
      stop("Snapshot catalogue must use a local folder inside the snapshot: ", name, call. = FALSE)
    source <- create_catalogue_source(file.path(directory, url))
    if (!startsWith(source$url, paste0(directory, "/")))
      stop("Snapshot catalogue must use a local folder inside the snapshot: ", name, call. = FALSE)
    configuration$catalogues[[name]]$source <- source
  }
  configuration
}

#' Write catalogue settings for a local snapshot
#' @param configuration Catalogue configuration containing the saved tables and lookups.
#' @param directory Existing snapshot directory with a local subdirectory per catalogue.
#' @return The two YAML paths, invisibly.
#' @details Lookup settings are saved with their effective values. Local sources
#'   are written relative to the snapshot directory. Source URLs, caches and
#'   credentials from the incoming configuration are discarded.
#' @export
write_catalogues_snapshot_configuration <- function(configuration, directory) {
  require_nonempty_string(directory, "directory")
  configuration <- unclass(configuration)
  configuration$catalogues <- lapply(configuration$catalogues, function(catalogue) {
    catalogue$source <- NULL
    catalogue
  })
  configuration <- normalize_catalogues_configuration(configuration)
  groups <- names(configuration$catalogues)
  if (any(groups %in% c(".", "..") | grepl("[/\\\\:]", groups)))
    stop("Snapshot catalogue names must be directory names.", call. = FALSE)
  if (any(!dir.exists(file.path(directory, groups))))
    stop("Create the local snapshot catalogue directories first.", call. = FALSE)
  sources <- list(schema_version = "1.0.0", catalogues =
    stats::setNames(lapply(groups, function(group) list(url = group)), groups))
  check_catalogue_yaml(sources, read_catalogues_sources_schema())
  configuration_path <- file.path(directory, "catalogues-configuration-snapshot.yaml")
  sources_path <- file.path(directory, "catalogues-sources-snapshot.yaml")
  yaml::write_yaml(configuration, configuration_path)
  yaml::write_yaml(sources, sources_path)
  invisible(c(configuration = configuration_path, sources = sources_path))
}

#' Save the catalogues used by one or more form models
#'
#' @param model A form model or a nonempty list of form models. Models can
#'   share tables and lookups. Previously resolved settings must agree with the
#'   supplied configuration.
#' @param configuration Catalogue configuration and sources returned by
#'   [read_catalogues_configuration()].
#' @param directory New folder for the snapshot.
#' @param offline Use only verified files already cached for these sources.
#' @return The snapshot directory path, invisibly. Read its settings with
#'   [read_catalogues_snapshot_configuration()].
#' @details Saves the union of the models' tables, aliases and lookup settings.
#'   Each table is retrieved once. The snapshot sources point to local folders.
#' @export
write_form_catalogue_snapshot <- function(model, configuration, directory, offline = FALSE) {
  require_nonempty_string(directory, "directory")
  if (file.exists(directory)) stop("Output already exists: ", directory, call. = FALSE)
  models <- if (inherits(model, "form_model")) list(model) else model
  if (!is.list(models) || !length(models) ||
      !all(vapply(models, inherits, logical(1), "form_model")))
    stop("Supply a form model or a nonempty list of form models.", call. = FALSE)

  definitions <- lapply(models, function(item) as_form_model(form_definition(item)))
  frozen <- lapply(models, function(item) {
    previous <- attr(item, "reference_lookups", exact = TRUE)
    if (!is.null(previous)) return(previous)
    resolved <- resolve_form_catalogue_lookups(item, configuration)
    attr(resolved, "reference_lookups", exact = TRUE)
  })
  settings <- build_snapshot_catalogues_configuration(frozen)
  if (!length(settings$catalogues)) stop("The models have no catalogue bindings.", call. = FALSE)
  groups <- names(settings$catalogues)
  if (any(groups %in% c(".", "..") | grepl("[/\\\\:]", groups)))
    stop("Snapshot catalogue names must be directory names.", call. = FALSE)
  catalogues <- lapply(groups, function(group) {
    load_catalogue_tables(names(settings$catalogues[[group]]$tables),
      configuration$catalogues[[group]]$source, offline = offline)
  })
  names(catalogues) <- groups
  for (i in seq_along(definitions)) {
    prepared <- prepare_form_catalogue_lookups(definitions[[i]], configuration, catalogues = catalogues)
    if (!identical(attr(prepared$model, "reference_lookups", exact = TRUE), frozen[[i]]))
      stop("Model lookup settings differ from the snapshot configuration.", call. = FALSE)
  }

  dir.create(dirname(directory), recursive = TRUE, showWarnings = FALSE)
  if (!dir.create(directory, mode = "0700", showWarnings = FALSE))
    stop("Cannot create snapshot directory: ", directory, call. = FALSE)
  completed <- FALSE
  on.exit(if (!completed) unlink(directory, recursive = TRUE), add = TRUE)
  for (group in groups) {
    write_catalogue_snapshot(catalogues[[group]], file.path(directory, group),
      alias_columns = lapply(settings$catalogues[[group]]$tables, names))
  }
  write_catalogues_snapshot_configuration(settings, directory)
  completed <- TRUE
  invisible(normalizePath(directory, mustWork = TRUE))
}

#' Write a local snapshot of one catalogue
#' @param catalogue Verified tables returned by [load_catalogue_tables()].
#' @param directory New directory for the local catalogue.
#' @param alias_columns Optional named list of lookup columns by table ID.
#'   With NULL, keep aliases for all columns of the selected tables.
#' @return The saved catalogue, with local CSV paths, invisibly.
#' @details Table bytes and source-relative CSV paths are preserved. The
#'   manifest and alias checksums reflect the files saved in the snapshot.
#' @seealso [write_catalogues_snapshot_configuration()]
#' @export
write_catalogue_snapshot <- function(catalogue, directory, alias_columns = NULL) {
  require_nonempty_string(directory, "directory")
  if (file.exists(directory)) stop("Output already exists: ", directory, call. = FALSE)
  inventory <- catalogue$catalogue
  validate_catalogue_manifest(inventory)
  csv_paths <- tolower(inventory$csv_path)
  if (anyDuplicated(csv_paths) || any(endsWith(csv_paths, "/")) ||
      any(csv_paths %in% c("catalogue.csv", "catalogue.yaml")))
    stop("Catalogue CSV paths must be distinct and separate from the metadata.", call. = FALSE)

  if (!is.null(alias_columns)) {
    require_unique_named_list(alias_columns, "alias_columns")
    for (id in names(alias_columns)) {
      if (!id %in% names(catalogue$data) || !is.character(alias_columns[[id]]) ||
          !all(alias_columns[[id]] %in% names(catalogue$data[[id]])))
        stop("Unknown snapshot table or alias column: ", id, call. = FALSE)
    }
  }

  dir.create(dirname(directory), recursive = TRUE, mode = "0700", showWarnings = FALSE)
  staging <- tempfile(".catalogue-", tmpdir = dirname(directory))
  if (!dir.create(staging, mode = "0700"))
    stop("Cannot stage catalogue: ", directory, call. = FALSE)
  on.exit(unlink(staging, recursive = TRUE), add = TRUE)
  for (row in which(inventory$id != "_aliases_")) {
    id <- inventory$id[[row]]
    path <- file.path(staging, inventory$csv_path[[row]])
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    if (!file.copy(catalogue$paths[[id]], path))
      stop("Cannot copy catalogue table: ", id, call. = FALSE)
    if (!file_matches_sha256(path, inventory$sha256[[row]]))
      stop("Snapshot SHA-256 mismatch for catalogue table: ", id, call. = FALSE)
  }

  alias_row <- which(inventory$id == "_aliases_")
  if (length(alias_row)) {
    alias_source <- catalogue$paths[["_aliases_"]]
    if (!file_matches_sha256(alias_source, inventory$sha256[[alias_row]]))
      stop("Snapshot SHA-256 mismatch for catalogue aliases.", call. = FALSE)
    aliases <- read_catalogue_csv(alias_source)
    aliases <- aliases[aliases$table %in% names(catalogue$data), , drop = FALSE]
    if (!is.null(alias_columns)) {
      selected <- vapply(seq_len(nrow(aliases)), function(row) {
        aliases$column[[row]] %in% alias_columns[[aliases$table[[row]]]]
      }, logical(1))
      aliases <- aliases[selected, , drop = FALSE]
    }
    grouped <- validate_catalogue_aliases(aliases, inventory, catalogue$data)
    for (id in names(catalogue$data)) attr(catalogue$data[[id]], "reference_aliases") <- grouped[[id]]
    if (nrow(aliases)) {
      path <- file.path(staging, inventory$csv_path[[alias_row]])
      dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
      utils::write.csv(aliases, path, row.names = FALSE, fileEncoding = "UTF-8")
      inventory$sha256[[alias_row]] <- compute_file_sha256(path)
    } else {
      inventory <- inventory[-alias_row, , drop = FALSE]
    }
  }

  inventory <- inventory[order(inventory$domain, inventory$id),
    c("domain", "id", setdiff(names(inventory), c("domain", "id"))), drop = FALSE]
  manifest <- file.path(staging, "catalogue.csv")
  utils::write.csv(inventory, manifest, row.names = FALSE, fileEncoding = "UTF-8")
  catalogue$publication$sha256 <- compute_file_sha256(manifest)
  yaml::write_yaml(catalogue$publication, file.path(staging, "catalogue.yaml"))
  if (file.exists(directory) || !file.rename(staging, directory))
    stop("Cannot save catalogue: ", directory, call. = FALSE)
  catalogue$catalogue <- inventory
  catalogue$paths <- stats::setNames(
    file.path(normalizePath(directory, winslash = "/", mustWork = TRUE), inventory$csv_path),
    inventory$id)
  invisible(catalogue)
}

#' Create a catalogue source
#'
#' @param url HTTP(S) base URL or local directory containing the selected
#'   catalogue.yaml and catalogue.csv files. URLs must not contain credentials, query strings or fragments.
#' @param cache Local cache directory. Defaults to a new temporary directory
#'   for this source in the current R session. Supply an explicit path to retain
#'   files across sessions. Different sources receive separate
#'   subdirectories. Use separate caches for separate authenticated identities.
#' @param headers Named HTTP header values, or a function returning them at
#'   request time. NULL sends no authentication headers.
#' @param timeout Positive request timeout in seconds.
#' @param max_connections Maximum simultaneous CSV downloads. The default is four.
#' @return A [catalogue_source-class] object. No files are downloaded.
#' @details Credentials stay in memory and are never written into the cache.
#'   Authenticated requests do not follow redirects; supply the final base URL.
#' @export
#' @examples
#' # Configure the reference catalogue sources.
#' catalogue_source <- create_catalogue_source(
#'   system.file("examples", "survey", "catalogues", "target", "code_lists", package = "form.model"),
#'                            cache = tempfile("references-"))
#' # Configure the reference catalogue sources.
#' catalogue_source
create_catalogue_source <- function(url, cache = tempfile("form.model-"), headers = NULL, timeout = 60,
                             max_connections = 4L) {
  require_nonempty_string(url, "url")
  require_nonempty_string(cache, "cache")
  if (!is.numeric(timeout) || length(timeout) != 1L || is.na(timeout) ||
      !is.finite(timeout) || timeout <= 0) stop("timeout must be a positive number.", call. = FALSE)
  if (!is.numeric(max_connections) || length(max_connections) != 1L ||
      is.na(max_connections) || !is.finite(max_connections) ||
      max_connections < 1 || max_connections != as.integer(max_connections))
    stop("max_connections must be a positive whole number.", call. = FALSE)
  remote <- grepl("^https?://", url)
  if (remote) {
    if (grepl("[?#[:cntrl:]]", url) || grepl("^https?://[^/]*@", url))
      stop("Use a base URL without credentials, query strings or fragments.", call. = FALSE)
    url <- paste0(sub("/+$", "", url), "/")
  } else {
    if (!dir.exists(url)) stop("Reference source directory does not exist.", call. = FALSE)
    url <- normalizePath(url, winslash = "/", mustWork = TRUE)
  }
  if (!is.function(headers)) resolve_http_headers(headers)
  structure(list(url = url, cache = path.expand(cache), remote = remote,
                 headers = headers, timeout = timeout,
                 max_connections = as.integer(max_connections)), class = "catalogue_source")
}

#' Print a catalogue source without authentication details
#' @param x A catalogue_source object.
#' @param ... Unused arguments.
#' @return x, invisibly.
#' @export
print.catalogue_source <- function(x, ...) {
  cat("Catalogue source: ", x$url, "\nCache: ", x$cache, "\n", sep = "")
  invisible(x)
}

# Catalogue retrieval --------------------------------------------------------

#' Retrieve selected tables from the configured catalogue
#' @param ids Exact catalogue IDs.
#' @param source Source configuration.
#' @param offline Use verified cache only.
#' @return Verified tables, paths, catalogue rows and publication metadata.
#' @details CSV values remain text, including leading zeros. The source selects
#'   the catalogue; the caller supplies its table IDs. No model interpretation occurs.
#'   When present, the reserved _aliases_ table (domain catalogue) is retrieved too,
#'   through the same source and verified cache. Its columns are table, column,
#'   alias and canonical. Alias targets are checked for the retrieved tables.
#'   Aliases are grouped once by table and column and attached to the retrieved
#'   tables. build_lookup_index() applies them automatically for the selected column.
#'   The reserved alias table is not returned in data and cannot be requested directly.
#' @examples
#' # Choose a temporary location for this example.
#' reference_cache_directory <- tempfile("references-")
#' # Configure the reference catalogue sources.
#' catalogue_source <- create_catalogue_source(
#'   system.file("examples", "survey", "catalogues", "target", "code_lists", package = "form.model"),
#'   reference_cache_directory)
#' # Retrieve the selected tables and verify their checksums.
#' reference_tables <- load_catalogue_tables(c("stations", "observers"), catalogue_source)
#' # Display the selected reference rows or values.
#' reference_tables$data$stations$code
#' # Remove the temporary files created by this example.
#' unlink(reference_cache_directory, recursive = TRUE)
#' @export
load_catalogue_tables <- function(ids, source, offline = FALSE) {
  if (!is.character(ids) || anyNA(ids) || any(!nzchar(ids)))
    stop("ids must contain nonempty reference names.", call. = FALSE)
  if ("_aliases_" %in% ids)
    stop("_aliases_ is reserved; request ordinary reference tables.", call. = FALSE)
  ids <- unique(ids)
  catalogue <- read_catalogue_manifest(source, offline = offline)
  missing <- setdiff(ids, catalogue$id)
  if (length(missing)) stop("References absent from catalogue: ", paste(missing, collapse = ", "), call. = FALSE)
  if (length(ids) && "_aliases_" %in% catalogue$id) ids <- unique(c(ids, "_aliases_"))
  selected <- catalogue[match(ids, catalogue$id), , drop = FALSE]
  paths <- stats::setNames(character(length(ids)), ids)
  tables <- stats::setNames(vector("list", length(ids)), ids)
  directory <- resolve_catalogue_cache_directory(source)
  paths[] <- ensure_cached_catalogue_files(source, selected, directory, offline)
  for (i in seq_along(ids)) {
    tables[[i]] <- read_catalogue_csv(paths[i])
  }
  if ("_aliases_" %in% names(tables)) {
    grouped_aliases <- validate_catalogue_aliases(tables[["_aliases_"]], catalogue, tables)
    for (table in names(grouped_aliases))
      attr(tables[[table]], "reference_aliases") <- grouped_aliases[[table]]
  }
  tables[["_aliases_"]] <- NULL
  list(data = tables, catalogue = selected, paths = paths,
       publication = attr(catalogue, "publication"))
}

#' Read the catalogue selected by a source
#' @param source Source configuration.
#' @param offline Use the verified cache only.
#' @return Catalogue rows with publication metadata.
#' @details Catalogue and CSV checksums are verified before cached files are replaced.
#' @examples
#' # Choose a temporary location for this example.
#' reference_cache_directory <- tempfile("references-")
#' # Configure the reference catalogue sources.
#' catalogue_source <- create_catalogue_source(
#'   system.file("examples", "survey", "catalogues", "target", "code_lists", package = "form.model"),
#'   reference_cache_directory)
#' # Read the catalogue and display its table IDs and versions.
#' read_catalogue_manifest(catalogue_source)[, c("id", "version")]
#' # Remove the temporary files created by this example.
#' unlink(reference_cache_directory, recursive = TRUE)
#' @export
read_catalogue_manifest <- function(source, offline = FALSE) {
  if (!is.logical(offline) || length(offline) != 1L || is.na(offline))
    stop("offline must be TRUE or FALSE.", call. = FALSE)
  directory <- resolve_catalogue_cache_directory(source)
  dir.create(directory, recursive = TRUE, showWarnings = FALSE)
  lock <- file.path(directory, ".catalogue-lock")
  if (!dir.create(lock, showWarnings = FALSE))
    stop("Reference cache is busy: ", directory, ".", call. = FALSE)
  on.exit(unlink(lock, recursive = TRUE), add = TRUE)
  metadata_name <- "catalogue.yaml"
  csv_name <- "catalogue.csv"
  pointer <- file.path(directory, metadata_name)
  if (offline) {
    if (!file.exists(pointer)) stop("No cached catalogue is available.", call. = FALSE)
    metadata <- read_catalogue_metadata(pointer)
  } else {
    staged <- tempfile("catalogue-", tmpdir = directory)
    on.exit(unlink(staged), add = TRUE)
    fetch_catalogue_file(source, metadata_name, staged)
    metadata <- read_catalogue_metadata(staged)
  }
  csv <- ensure_cached_catalogue_file(source, csv_name, metadata$sha256, directory, offline, id = "catalogue")
  catalogue <- read_catalogue_csv(csv)
  validate_catalogue_manifest(catalogue)
  if (!offline) replace_cache_file(staged, pointer)
  attr(catalogue, "publication") <- metadata
  catalogue
}

# Lookup matching ------------------------------------------------------------

#' Reference lookup index objects
#'
#' An S3 `lookup_index` is a list retaining reference values, their rows and reusable matching indexes.
#'
#' @section Construction:
#' Use [build_lookup_index()] to index a reference table, character vector or list of text values.
#'
#' [prepare_form_catalogue_lookups()] and [prepare_catalogue_mapping()] also create these objects internally.
#'
#' Catalogue aliases attached to the selected lookup column are incorporated automatically.
#'
#' @section Structure:
#' - `data`: the input data retained for this index, in row order.
#' - `column`: the lookup column for a data frame, or `NULL` for a vector or list.
#' - `values`: the reference values used for matching.
#' - `matching` and `ignore_case`: the selected comparison policy.
#' - `aliases`: a named character vector from accepted aliases to canonical values.
#' - `exact`, `normalized` and `alias_rows`: internal lookup structures containing row positions.
#'
#' Preparation may add a `lookup` specification.
#'
#' Model-based preparation also adds `version`, containing the reference table's SHA-256 checksum.
#'
#' @section Use:
#' Pass the object to [find_matching_row_indices()] to obtain matching row indexes for each supplied value.
#'
#' Those indexes address this object's `data`; they are not necessarily row numbers in the original CSV.
#'
#' Exact matches take precedence over aliases, followed by configured normalized-name matching.
#'
#' Duplicate matches remain separate candidates. Rebuild the index after changing its data or lookup policy.
#'
#' There are no class-specific S3 methods; use the lookup function rather than editing the internal indexes.
#'
#' @seealso [build_lookup_index()], [find_matching_row_indices()], [prepared_catalogue_mapping-class]
#' @name lookup_index-class
NULL

#' Build a shared lookup over reference rows
#' @param data Reference table, character vector or list of text values. Rows are retained in order.
#' @param column Lookup column when data is a data frame; otherwise NULL.
#' @param matching "exact" or "name" for optional normalized-name fallback.
#' @param ignore_case Ignore case in keys, aliases and name fallback? Defaults to TRUE.
#' @return A [lookup_index-class] object retaining the original data, values and row indexes.
#' @details Lookup keys are plain text. Values are never converted to text implicitly.
#'   Reference matching supports text fields only. Catalogue aliases attached to
#'   the selected column are applied automatically.
#'   Inspect index$aliases for that lookup's alias-to-canonical mappings.
#'   Exact matches take precedence over aliases, then name fallback.
#'   Duplicate rows remain separate matches. No catalogue-specific validity policy
#'   is applied: callers decide whether any match or exactly one match is required.
#'   Submitted and reference values are unchanged.
#' @examples
#' # Prepare species.
#' reference_species_table <- data.frame(code = c("001", "002"), label = c("First", "Second"))
#' # Prepare reference index.
#' lookup_index <- build_lookup_index(reference_species_table, "code")
#' # Prepare reference rows.
#' reference_rows <- find_matching_row_indices(lookup_index, c("001", "unknown"))
#' # Display the selected reference rows or values.
#' lookup_index$data[reference_rows[[1]], , drop = FALSE]
#' # Display the number of matching rows for each submitted value.
#' lengths(reference_rows)
#' @export
build_lookup_index <- function(data, column = NULL, matching = "exact",
                            ignore_case = TRUE) {
  aliases <- if (is.character(column) && length(column) == 1L && !is.na(column))
    attr(data, "reference_aliases", exact = TRUE)[[column]] else NULL
  if (is.null(aliases)) aliases <- character()
  if (length(aliases)) {
    resolve_lookup_aliases(data.frame(alias = names(aliases), canonical = unname(aliases)),
      "reference", column, data[[column]], ignore_case)
  }
  if (!is.null(attr(data, "reference_aliases", exact = TRUE)))
    attr(data, "reference_aliases") <- if (length(aliases)) stats::setNames(list(aliases), column) else NULL
  build_lookup_index_with_aliases(data, column, matching, aliases, ignore_case)
}

#' Find matching reference rows
#' @param index Lookup from build_lookup_index() or prepare_form_catalogue_lookups().
#' @param values Character vector or list of text values; NULL and NA indicate missing values.
#' @return One integer vector per input value, containing matching positions in
#'   index$data and index$values. Unknown or missing values return integer(0).
#'   Multiple positions are preserved; no arbitrary canonical row is selected.
#' @details Repeated values share a lookup. Use lengths() for match counts and
#'   the returned positions to retrieve canonical codes or complete entity rows.
#' @export
find_matching_row_indices <- function(index, values) {
  # Saved validation batches can contain indexes from earlier package versions.
  if (!inherits(index, c("lookup_index", "reference_index")))
    stop("Use build_lookup_index() first", call. = FALSE)
  values <- lapply(seq_along(values), function(i) values[[i]])
  present <- !vapply(values, is_missing_lookup_value, logical(1))
  if (any(!vapply(values[present], is_lookup_text, logical(1))))
    stop("Malformed submitted reference keys", call. = FALSE)
  result <- rep(list(integer()), length(values))
  values <- values[present]
  keys <- vapply(values, encode_lookup_key, character(1), ignore_case = index$ignore_case)
  first <- !duplicated(keys)
  distinct <- keys[first]
  submitted <- values[first]
  rows <- lapply(seq_along(distinct), function(i) {
    found <- index$exact[[distinct[[i]]]]
    if (length(found)) return(found)
    value <- submitted[[i]]
    if (index$ignore_case) value <- tolower(value)
    if (value %in% names(index$alias_rows)) return(index$alias_rows[[value]])
    if (index$matching == "name") {
      key <- build_name_match_keys(value, index$ignore_case)
      if (!is.na(key) && length(index$normalized[[key]])) return(index$normalized[[key]])
    }
    integer()
  })
  result[present] <- rows[match(keys, distinct)]
  result
}

# Form-model integration -----------------------------------------------------

#' Resolve a model's named reference lookups
#' @param model A form model with named reference bindings.
#' @param configuration Catalogue definitions from read_catalogues_configuration().
#'   May be NULL only when the model is already resolved.
#' @return A checked form model with explicit lookup settings and a
#'   reference_lookups attribute freezing the resolved definitions.
#' @details Already resolved models retain their frozen definitions. Supplying a
#'   new configuration for such a model is rejected; resolve the original model instead.
#'   No catalogue rows are loaded. Unknown table or lookup names fail immediately.
#' @examples
#' # Load the requested form model.
#' form_model_definition <- form.model::read_form_model(
#'   "examples/survey/form-model.yaml", "form.model"
#' )
#' # Read the named reference lookup settings.
#' catalogue_directory <- system.file(
#'   "examples", "survey", "catalogues", "target", package = "form.model"
#' )
#' catalogue_configuration <- read_catalogues_configuration(
#'   file.path(catalogue_directory, "catalogues-configuration.yaml"),
#'   sources_path = file.path(catalogue_directory, "catalogues-sources.yaml")
#' )
#' # Resolve reference lookups without changing the original form model.
#' reference_resolved_form_model <- resolve_form_catalogue_lookups(
#'   form_model_definition, catalogue_configuration)
#' # Display the returned values.
#' names(attr(reference_resolved_form_model, "reference_lookups"))
#' @export
resolve_form_catalogue_lookups <- function(model, configuration = NULL) {
  frozen <- attr(model, "reference_lookups", exact = TRUE)
  if (!is.null(frozen)) {
    if (!is.null(configuration)) stop("Resolve the original model to change lookup configuration", call. = FALSE)
    return(model)
  }
  if (is.null(configuration)) stop("Supply a lookup configuration for unresolved bindings", call. = FALSE)
  if (!inherits(configuration, "catalogue_configuration"))
    stop("Expected a reference configuration from read_catalogues_configuration().", call. = FALSE)
  definition <- form_definition(model)
  resolved <- list()
  for (sheet in names(definition$sheets)) {
    for (field in names(definition$sheets[[sheet]]$fields)) {
      binding <- definition$sheets[[sheet]]$fields[[field]]$reference
      if (is.null(binding)) next
      if (identical(binding$table, "_aliases_"))
        stop("_aliases_ is reserved for catalogue aliases, not form-model bindings.", call. = FALSE)
      group <- binding$catalogue
      lookup <- configuration$catalogues[[group]]$tables[[binding$table]][[binding$lookup]]
      if (is.null(lookup))
        stop("Unknown reference lookup: ", group, "/", binding$table, "/", binding$lookup, call. = FALSE)
      if (identical(lookup$matching, "name") &&
          definition$sheets[[sheet]]$fields[[field]]$type != "string")
        stop("Name matching requires a string field: ", sheet, ".", field, call. = FALSE)
      key <- paste(group, binding$table, binding$lookup, sep = "/")
      spec <- c(list(catalogue = group, table = binding$table, name = binding$lookup,
                     column = binding$lookup,
                     catalogue_label = if (is.null(configuration$catalogues[[group]]$label)) group else
                       configuration$catalogues[[group]]$label), lookup)
      if (!is.null(resolved[[key]]) && !identical(resolved[[key]], spec))
        stop("Conflicting lookup definitions for snapshot: ", key, call. = FALSE)
      resolved[[key]] <- spec
    }
  }
  model <- as_form_model(definition)
  attr(model, "reference_lookups") <- resolved
  model
}

#' Prepare reference values selected by a model
#' @param model An unresolved form model with named lookup bindings.
#' @param configuration Catalogue configuration with sources from read_catalogues_configuration().
#' @param offline Use verified cached files only; defaults to FALSE.
#' @param catalogues Optional results from [load_catalogue_tables()], named by catalogue.
#'   Supply these to build lookups from tables already in memory.
#' @return A list containing model (the resolved model) and references (named
#'   indexes with values, complete rows, lookup settings and provenance).
#'   The supplied model is unchanged.
#' @details Table IDs and lookup columns come exclusively from the model's resolved
#'   bindings. Each required table is retrieved once per catalogue. Empty lookup
#'   values are excluded; duplicate rows and canonical spelling are retained.
#'   Catalogue aliases are grouped once by table and column. Each required lookup
#'   is indexed with only its own aliases and can be passed to find_matching_row_indices().
#'   Alias file paths and checksums are recorded in provenance.
#'   Missing sources, tables or columns raise errors.
#'   No validation rules are run.
#' @examples
#' # Load the requested form model.
#' form_model_definition <- form.model::read_form_model(
#'   "examples/survey/form-model.yaml", "form.model"
#' )
#' # Read the catalogue sources and lookup definitions.
#' catalogue_directory <- system.file(
#'   "examples", "survey", "catalogues", "target", package = "form.model"
#' )
#' catalogue_configuration <- read_catalogues_configuration(
#'   file.path(catalogue_directory, "catalogues-configuration.yaml"),
#'   sources_path = file.path(catalogue_directory, "catalogues-sources.yaml")
#' )
#' # Use a temporary cache for this example.
#' reference_cache_directory <- tempfile("model-references-")
#' # Assign the temporary cache to each catalogue source.
#' for (catalogue in names(catalogue_configuration$catalogues))
#'   catalogue_configuration$catalogues[[catalogue]]$source$cache <- reference_cache_directory
#' # Prepare the reference tables required by the form model.
#' reference_preparation <- prepare_form_catalogue_lookups(
#'   form_model_definition, catalogue_configuration
#' )
#' # Display the returned values.
#' names(reference_preparation$references)
#' # Display the selected reference rows or values.
#' reference_preparation$references[["registries/contacts/email"]]$data
#' # Remove the temporary files created by this example.
#' unlink(reference_cache_directory, recursive = TRUE)
#' @export
prepare_form_catalogue_lookups <- function(model, configuration, offline = FALSE, catalogues = NULL) {
  if (!is.logical(offline) || length(offline) != 1L || is.na(offline))
    stop("offline must be TRUE or FALSE", call. = FALSE)
  resolved_model <- resolve_form_catalogue_lookups(model, configuration)
  sources <- lapply(configuration$catalogues, `[[`, "source")
  lookups <- attr(resolved_model, "reference_lookups", exact = TRUE)
  groups <- unique(vapply(lookups, `[[`, character(1), "catalogue"))
  missing <- setdiff(groups, names(sources))
  if (length(missing)) stop("Missing reference sources: ", paste(missing, collapse = ", "), call. = FALSE)
  prepared_catalogues <- stats::setNames(lapply(groups, function(group) {
    selected <- Filter(function(lookup) identical(lookup$catalogue, group), lookups)
    ids <- unique(vapply(selected, `[[`, character(1), "table"))
    if (is.null(catalogues)) load_catalogue_tables(ids, sources[[group]], offline = offline)
    else require_loaded_catalogue_tables(ids, catalogues[[group]], group)
  }), groups)
  references <- list()
  provenance <- list()
  for (id in names(lookups)) {
    lookup <- lookups[[id]]
    catalogue <- prepared_catalogues[[lookup$catalogue]]
    data <- catalogue$data[[lookup$table]]
    if (!lookup$column %in% names(data))
      stop("Missing lookup column: ", lookup$table, ".", lookup$column, call. = FALSE)
    values <- data[[lookup$column]]
    selected <- !is.na(values) & nzchar(values)
    sha256 <- catalogue$catalogue$sha256[[match(lookup$table, catalogue$catalogue$id)]]
    data <- data[selected, , drop = FALSE]
    attr(data, "reference_aliases") <- attr(data, "reference_aliases", exact = TRUE)[lookup$column]
    references[[id]] <- build_lookup_index(data, lookup$column,
      matching = lookup$matching, ignore_case = lookup$ignore_case)
    references[[id]]$version <- sha256
    references[[id]]$lookup <- lookup
    provenance[[id]] <- list(path = catalogue$paths[[lookup$table]], column = lookup$column,
      sha256 = sha256, status = "available")
    if ("_aliases_" %in% catalogue$catalogue$id) {
      alias_row <- match("_aliases_", catalogue$catalogue$id)
      provenance[[id]]$aliases <- list(path = catalogue$paths[["_aliases_"]],
        sha256 = catalogue$catalogue$sha256[[alias_row]])
    }
  }
  attr(references, "reference_lookups") <- lookups
  attr(references, "provenance") <- provenance
  list(model = resolved_model, references = references)
}
