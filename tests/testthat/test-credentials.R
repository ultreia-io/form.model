test_that("dynamic headers are refreshed for each request and hidden when printed", {
  header_calls <- 0L
  sent_headers <- list()
  source <- create_catalogue_source("https://example.org/", withr::local_tempdir(), headers = function() {
    header_calls <<- header_calls + 1L
    c(Authorization = paste("Bearer private-token", header_calls))
  })
  expect_identical(header_calls, 0L)
  source_output <- capture.output(print(source))
  expect_identical(header_calls, 0L)
  expect_false(any(grepl("private-token", source_output, fixed = TRUE)))
  original_set_headers <- set_catalogue_request_headers
  local_mocked_bindings(set_catalogue_request_headers = function(handle, headers) {
    sent_headers[[length(sent_headers) + 1L]] <<- headers
    original_set_headers(handle, headers)
  }, .package = "form.model")
  create_catalogue_http_request(source, "first.csv")
  create_catalogue_http_request(source, "second.csv")
  expect_identical(sent_headers, list(list(Authorization = "Bearer private-token 1"),
    list(Authorization = "Bearer private-token 2")))
})

test_that("invalid headers and transport errors do not reveal secrets", {
  secret <- "private-secret-value"
  source <- create_catalogue_source("https://example.org/", withr::local_tempdir(),
    headers = function() c(Authorization = paste0(secret, "\r\nInjected: value")))
  header_error <- tryCatch(create_catalogue_http_request(source, "table.csv"), error = identity)
  expect_s3_class(header_error, "error")
  expect_match(conditionMessage(header_error), "named HTTP header strings")
  expect_false(grepl(secret, conditionMessage(header_error), fixed = TRUE))
  source <- create_catalogue_source("https://example.org/", withr::local_tempdir(),
    headers = c(Authorization = secret))
  local_mocked_bindings(download_catalogue_http_file = function(...) stop(paste("Transport failed", secret)),
    .package = "form.model")
  transport_error <- tryCatch(read_catalogue_manifest(source), error = identity)
  expect_s3_class(transport_error, "error")
  expect_match(conditionMessage(transport_error), "Could not download reference resource")
  expect_false(grepl(secret, conditionMessage(transport_error), fixed = TRUE))
})

test_that("password prompts handle success, cancellation and empty replies", {
  skip_if_not_installed("askpass")
  withr::local_envvar(c(FORM_REFERENCE_PROMPT_PASSWORD = NA))
  sources_path <- withr::local_tempfile(fileext = ".yaml")
  writeLines(c('schema_version: "1.0.0"', 'catalogues:', '  registries:',
    '    url: https://example.org/', '    user: reader',
    '    password: !env FORM_REFERENCE_PROMPT_PASSWORD'), sources_path)
  for (reply in list(NULL, "", NA_character_, "private-prompt-secret")) local({
    local_mocked_bindings(prompt_catalogue_password = function(variable) reply, .package = "form.model")
    if (is.null(reply)) {
      expect_error(read_survey_catalogues(sources_path, prompt = TRUE), "Password entry cancelled")
    } else if (is.na(reply) || !nzchar(reply)) {
      expect_error(read_survey_catalogues(sources_path, prompt = TRUE), "Password must not be empty")
    } else {
      catalogue_configuration <- read_survey_catalogues(sources_path, prompt = TRUE)
      source <- catalogue_configuration$catalogues$registries$source
      expected_header <- paste("Basic", base64enc::base64encode(charToRaw(paste0("reader:", reply))))
      expect_identical(source$headers[["Authorization"]], expected_header)
      expect_false(any(grepl(reply, capture.output(print(source)), fixed = TRUE)))
    }
  })
})

test_that("Basic authentication rejects ambiguous usernames without exposing credentials", {
  sources_path <- configuration_yaml(list(schema_version = "1.0.0",
    catalogues = list(registries = list(url = "https://example.org/", user = "reader:other",
      password = "private-test-secret"))))
  error <- tryCatch(read_survey_catalogues(sources_path), error = identity)
  expect_s3_class(error, "error")
  expect_match(conditionMessage(error), "user must not contain a colon")
  expect_false(grepl("private-test-secret", conditionMessage(error), fixed = TRUE))
})

test_that("missing prompt support reports the required package without attempting input", {
  withr::local_envvar(c(FORM_REFERENCE_PROMPT_PASSWORD = NA))
  local_mocked_bindings(can_prompt_catalogue_password = function() FALSE,
    .package = "form.model")
  expect_error(resolve_catalogue_environment_value("FORM_REFERENCE_PROMPT_PASSWORD", prompt = TRUE),
    "Install askpass to use the secure password prompt", fixed = TRUE)
})

test_that("secure password prompting identifies the missing variable", {
  skip_if_not_installed("askpass")
  variable <- "FORM_REFERENCE_PROMPT_PASSWORD"
  withr::local_envvar(c(FORM_REFERENCE_PROMPT_PASSWORD = NA))
  prompts <- character()
  withr::local_options(list(askpass = function(prompt) {
    prompts <<- c(prompts, prompt)
    "fixture-password"
  }))

  expect_identical(resolve_catalogue_environment_value(variable, prompt = TRUE), "fixture-password")
  expect_identical(prompts, paste("Password for", variable))
  expect_identical(Sys.getenv(variable, unset = NA_character_), NA_character_)
})
