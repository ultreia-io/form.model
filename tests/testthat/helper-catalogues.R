survey_catalogue_directory <- function() {
  system.file("examples", "survey", "catalogues", "target", package = "form.model", mustWork = TRUE)
}

read_survey_catalogues <- function(sources_path = file.path(survey_catalogue_directory(), "catalogues-sources.yaml"),
                                   prompt = FALSE) {
  read_catalogues_configuration(file.path(survey_catalogue_directory(), "catalogues-configuration.yaml"),
    sources_path = sources_path, prompt = prompt)
}

configuration_yaml <- function(configuration, envir = parent.frame()) {
  path <- tempfile(fileext = ".yaml")
  yaml::write_yaml(configuration, path)
  withr::defer(unlink(path), envir = envir)
  path
}
