# Keep private topics in the installed R help and exclude them from the website.
site <- pkgdown::as_pkgdown()
site$topics <- site$topics[!site$topics$internal, ]

static_docs <- list.files("inst/doc", pattern = "[.]md$", full.names = TRUE)
static_pages <- sub("[.]md$", ".html", basename(static_docs))
local({
  # Let pkgdown render the shipped Markdown through its native home pages.
  copies <- file.path(".github", basename(static_docs))
  if (any(file.exists(copies))) {
    stop("Markdown pages already exist in .github: ",
      paste(copies[file.exists(copies)], collapse = ", "), call. = FALSE)
  }
  copied <- file.copy(static_docs, ".github")
  on.exit(unlink(copies[copied]))
  if (!all(copied)) stop("Could not prepare the Markdown pages.", call. = FALSE)

  pkgdown::clean_site(site, force = TRUE)
  pkgdown::build_site(site, new_process = FALSE, preview = FALSE,
    install = getOption("form.model.website.install", TRUE))
})

# Publish the packaged schemas and examples with their original paths.
resource_directories <- c("schema", "examples")
if (!all(file.copy(file.path("inst", resource_directories), "docs", recursive = TRUE)))
  stop("Could not copy the package downloads into the website.", call. = FALSE)

# Bundle the same resources for downloading together.
package_version <- read.dcf("DESCRIPTION", fields = "Version")[[1L]]
archive_name <- paste0("form.model-resources-", package_version, ".zip")
zip::zipr(file.path(normalizePath("docs"), archive_name), resource_directories, root = "inst")
if (!file.copy(file.path("docs", archive_name), file.path("docs", "form.model-resources.zip")))
  stop("Could not publish the stable download for the example files and schemas.", call. = FALSE)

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
  if (page_path %in% static_pages) {
    # Installed Markdown links reach sibling package directories from doc/.
    page_html <- gsub('href="\\.\\./(schema|examples)/', 'href="\\1/', page_html)
    source_name <- sub("[.]html$", ".md", page_path)
    page_html <- gsub(paste0(".github/", source_name), paste0("inst/doc/", source_name),
      page_html, fixed = TRUE)
  }
  writeLines(page_html, page_file)
}
