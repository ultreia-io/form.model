# Public operations ---------------------------------------------------------

#' Require one nonempty string
#' @param value Value to check without trimming or coercion.
#' @param label Argument name used in the error message.
#' @return The original string, invisibly. Invalid values raise an argument error.
#' @examples
#' path <- require_nonempty_string("form.yaml", "path")
#' @export
require_nonempty_string <- function(value, label) {
  if (!is_nonempty_string(value))
    stop(label, " must be one nonempty string.", call. = FALSE)
  invisible(value)
}

#' Require a list with unique nonempty names
#' @param value List to check. Empty lists are allowed.
#' @param label Argument name used in the error message.
#' @return The original list, invisibly. Invalid values raise an argument error.
#' @examples
#' options <- require_unique_named_list(list(ignore_case = TRUE), "options")
#' @export
require_unique_named_list <- function(value, label) {
  keys <- names(value)
  if (!is.list(value) || is.data.frame(value) ||
      (length(value) && (is.null(keys) || anyNA(keys) || any(!nzchar(keys)) || anyDuplicated(keys)))) {
    stop(label, " must be a list with unique nonempty names", call. = FALSE)
  }
  invisible(value)
}

# Internal helpers ---------------------------------------------------------

#' Check whether a value is one nonempty string
#' @param value Value to check without trimming or coercion.
#' @return TRUE for a nonmissing character scalar with at least one character.
#' @keywords internal
is_nonempty_string <- function(value) {
  is.character(value) && length(value) == 1L && !is.na(value) && nzchar(value)
}
