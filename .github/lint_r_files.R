# load necessary packages
if ("renv:shims" %in% search()) {
  # check if renv is being used in repo
  # then update renv with already installed packages
  message("Repo is using renv, re-hydrating packages from cache")
  renv::hydrate(c("magrittr", "stringr", "lintr"))
}
# for pipes
install.packages(c("magrittr"), quietly=TRUE)
library(magrittr)
 # for regex matching
library(stringr)
# for linting (duh)
library(lintr)

# get all R and R Markdown files in the directory
all_r_files = list.files(pattern = "(\\.R$)|(\\.Rmd$)", ignore.case = TRUE, recursive = TRUE)

# filter out any R files in the `renv` directory
files_to_lint = all_r_files %>% .[!str_detect(., "^renv/")]

# takes linting output and prints a human-readable message
print_lint_msg = function(lint_vect) {
    message(paste("FILE NAME: ", lint_vect["filename"],"Line", lint_vect["line_number"], ":", lint_vect["message"], sep=" "))
}

lint_results = lapply(files_to_lint, lint) %>% unlist(recursive = FALSE) %>% lapply(unlist)
lint_results = lint_results[lengths(lint_results) > 0]

# lintr only returns anything if there are issues found
# so if there are any linting results, issues were found. Test does not fail.
if (length(lint_results) > 0) {
  print("The following issues were detected by lintr:")
  lint_results %>% lapply(print_lint_msg)
}
