# Changelog

## 0.0.2

- Updated: The client is generated from the kernel's core contract `share/api/exponential-core.openapi.json`
  (schema `32822b8b68a6`, published by se7enxweb/exponential since `d867300022`, before `da5fb4df49c5`), the read API with the editorial, media and access feature sets. The scripts take
  `CONTRACT=core|extended` (default core).
- Added: The operations of the editorial, media and access feature sets: drafts, versions, diff, locks, locations,
  translations, approval, scheduling, preview tokens, uploads, image aliases and focal points, access checks.
- Updated: `GET /resolve` takes `urlAlias`; `path` is deprecated and still accepted.
- Updated: `Content` is one object schema instead of an `allOf`, every cacheable GET takes `If-None-Match`, and eztags
  fields carry `<field>_tags`.
- Added: An exported function for every operation, POST, PUT, PATCH and DELETE too: the generator writes `R/generated-operations.R` (with roxygen documentation from the contract) for every operation `R/operations.R` does not write by hand; a required request body is the argument after the parameters, an optional one `body =`, a named list written as JSON by the types of the contract.
- Added: List parameters (`style: form, explode: false`) take a vector and are sent comma separated; a `oneOf` of several shapes or a list of several types is checked as any JSON value; validation keywords are read and left to the API.
- Updated: `exp_resolve_path(client, url_alias)` sends the alias as `urlAlias` and as `path`, which kernels from before `urlAlias` require. A content answer is the `Content` schema (class `exponentialcms_content`).
- Updated: `Version` 0.0.2 in DESCRIPTION. The Contract workflow authenticates the kernel API call with the workflow token, and a run dispatched on a branch commits the regenerated client to that branch.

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
