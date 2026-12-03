# Keep private topics in the installed R help and exclude them from the website.
site <- pkgdown::as_pkgdown()
site$topics <- site$topics[!site$topics$internal, ]

pkgdown::clean_site(site, force = TRUE)
pkgdown::init_site(site)
pkgdown::build_site(site, new_process = FALSE, install = TRUE, preview = FALSE)

# Publish the packaged schemas and examples with their original paths.
resource_directories <- c("schema", "examples")
if (!all(file.copy(file.path("inst", resource_directories), "docs", recursive = TRUE)))
  stop("Could not copy the package downloads into the website.", call. = FALSE)

# Bundle the same resources for downloading together.
package_version <- read.dcf("DESCRIPTION", fields = "Version")[[1L]]
archive_name <- paste0("form.model-resources-", package_version, ".zip")
zip::zipr(file.path(normalizePath("docs"), archive_name), resource_directories, root = "inst")

# Include the licence file linked from the maintainer documentation.
if (!file.copy("LICENSE", "docs/LICENSE", overwrite = TRUE))
  stop("Could not copy the licence into the website.", call. = FALSE)

# Make generated links to this site independent of its deployment address.
site_url <- yaml::read_yaml("_pkgdown.yml")$url
for (page_path in list.files("docs", pattern = "[.]html$", recursive = TRUE)) {
  page_directory <- dirname(page_path)
  page_depth <- if (page_directory == ".") 0L else length(strsplit(page_directory, "/", fixed = TRUE)[[1L]])
  page_prefix <- paste(rep("../", page_depth), collapse = "")
  page_file <- file.path("docs", page_path)
  page_html <- readLines(page_file, warn = FALSE)
  for (attribute in c('href="', 'src="')) {
    page_html <- gsub(paste0(attribute, site_url, '"'),
      paste0(attribute, page_prefix, 'index.html"'), page_html, fixed = TRUE)
    page_html <- gsub(paste0(attribute, site_url), paste0(attribute, page_prefix), page_html, fixed = TRUE)
  }
  writeLines(page_html, page_file)
}
