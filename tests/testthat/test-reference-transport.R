# Use curl's file transport to exercise the download helpers without network access.
local_download_handle <- function(path) {
  absolute_path <- normalizePath(path, winslash = "/", mustWork = TRUE)
  if (!startsWith(absolute_path, "/")) absolute_path <- paste0("/", absolute_path)
  curl::new_handle(url = paste0("file://", utils::URLencode(absolute_path, repeated = TRUE)))
}

test_that("single downloads preserve the exact bytes of the source", {
  directory <- withr::local_tempdir()
  source_path <- file.path(directory, "station codes.csv")
  destination <- file.path(directory, "received.csv")
  source_bytes <- charToRaw("code\r\n001\r\n")
  writeBin(source_bytes, source_path)

  download_reference_http_file(local_download_handle(source_path), destination)
  expect_identical(readBin(destination, "raw", n = length(source_bytes) + 1L), source_bytes)
})

test_that("batch downloads retain destination order and report individual failures", {
  directory <- withr::local_tempdir()
  source_paths <- file.path(directory, c("first source.csv", "missing.csv", "last source.csv"))
  destinations <- file.path(directory, c("last output.csv", "missing output.csv", "first output.csv"))
  first_bytes <- charToRaw("code\r\n001\r\n")
  last_bytes <- charToRaw("code\n002\n")
  writeBin(first_bytes, source_paths[[1L]])
  writeBin(raw(), source_paths[[2L]])
  writeBin(last_bytes, source_paths[[3L]])
  handles <- lapply(source_paths, local_download_handle)
  unlink(source_paths[[2L]])

  transfers <- download_reference_http_files(handles, destinations)
  expect_identical(unname(transfers$success), c(TRUE, FALSE, TRUE))
  expect_identical(readBin(destinations[[1L]], "raw", n = length(first_bytes) + 1L), first_bytes)
  expect_identical(readBin(destinations[[3L]], "raw", n = length(last_bytes) + 1L), last_bytes)
})
