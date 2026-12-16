# Changelog

## 0.0.1

- Added: The R client of the content REST API `/api/content/v1`, generated from the kernel's core contract
  (OpenAPI 3.1, schema da5fb4df49c5): every schema and every operation as data, an exported function for every
  operation and `exp_call()` for any of them, with its arguments checked against the contract before anything is
  sent; R 4.1 or later on httr2 and jsonlite.
- Added: Data frames: pages of children and search results and the class list become data frames (tibbles when
  tibble is installed), one row per item with `published` and `modified` as POSIXct and the fields as a
  list-column; `exp_children_df()`, `exp_search_df()`, `exp_all_children()` (through the cursors) and
  `exp_each_child()`.
- Added: Errors as classed conditions (`exponentialcms_error`) with the RFC 9457 problem details of the API and
  `Retry-After`, 304 to `If-None-Match` as `exponentialcms_not_modified`, and the headers of an answer
  (`exp_meta()`: ETag, schema hash, cache tags, request id).
- Added: CI validates the contract, checks that the generated client and the roxygen documentation are current, and
  runs R CMD check --as-cran with testthat and httptest2 on R release, devel and oldrel on Linux and on R release on
  macOS and Windows; the Contract workflow regenerates the client from the kernel's current contract and opens a
  pull request; the Release workflow publishes a tag as a GitHub release with the checked source package.
