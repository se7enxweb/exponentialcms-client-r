# exponentialcms 0.0.2

* Generated from the kernel's current core contract (schema 32822b8b68a6) with the editorial, media and access
  feature sets: an exported function for every operation, POST, PUT, PATCH and DELETE too (R/generated-operations.R),
  with the request body as a named list written as JSON by the types of the contract.
* List parameters are sent comma separated; `exp_resolve_path()` sends a URL alias as `urlAlias` and as `path`.
* A content is the `Content` schema of the contract (no longer an alias of `ContentBase`).

# exponentialcms 0.0.1

* First version: the R client of the 'Exponential' content REST API `/api/content/v1`, generated from the kernel's
  core contract (OpenAPI 3.1, schema da5fb4df49c5), with an exported function for every operation, arguments checked
  against the contract, data frames of pages and class lists, classed error conditions with the problem details of
  the API, and the headers of every answer (`exp_meta()`).
