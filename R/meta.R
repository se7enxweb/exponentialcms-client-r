exp_new_meta <- function(status, headers) {
  plain <- unclass(headers)
  header <- function(name) {
    index <- which(tolower(names(plain)) == tolower(name))
    if (length(index) == 0L) NA_character_ else as.character(plain[[index[[1]]]][[1]])
  }
  number <- function(name) {
    value <- suppressWarnings(as.integer(trimws(header(name))))
    if (length(value) == 1L) value else NA_integer_
  }
  tags <- header("X-Exponential-Cache-Tags")
  structure(
    list(
      status = as.integer(status),
      etag = header("ETag"),
      schema = header("X-Exponential-Schema"),
      cache_tags = if (is.na(tags)) character() else Filter(nzchar, strsplit(tags, "[,[:space:]]+")[[1]]),
      request_id = header("X-Request-Id"),
      rate_limit_remaining = number("X-RateLimit-Remaining"),
      retry_after = number("Retry-After"),
      headers = headers
    ),
    class = "exponentialcms_meta"
  )
}

#' The headers of an answer
#'
#' Every value a call answers carries the meta of its answer as an attribute; a condition carries it as `meta`.
#'
#' @param x A value a call answered, or a condition it signaled.
#' @return An `exponentialcms_meta`: a list with `status`, `etag` (to send as `if_none_match` next time),
#'   `schema` (`X-Exponential-Schema`, the schema hash of the installation's contract), `cache_tags`,
#'   `request_id`, `rate_limit_remaining`, `retry_after` and all `headers`; `NULL` when `x` has none.
#'   `exp_schema_matches()` is `TRUE` when the installation serves the contract this client was generated from
#'   ([exp_schema_hash()]).
#' @examples
#' \dontrun{
#' content <- exp_get_content(client, 57)
#' meta <- exp_meta(content)
#' meta$etag
#' exp_schema_matches(meta)
#' }
#' @export
exp_meta <- function(x) {
  if (inherits(x, "exponentialcms_meta")) return(x)
  if (inherits(x, "exponentialcms_error")) return(x$meta)
  attr(x, "exponentialcms_meta", exact = TRUE)
}

#' @rdname exp_meta
#' @param meta An `exponentialcms_meta`, or a value that carries one.
#' @export
exp_schema_matches <- function(meta) {
  meta <- exp_meta(meta)
  !is.null(meta) && identical(meta$schema, .exp_schema_hash)
}

#' @export
print.exponentialcms_meta <- function(x, ...) {
  cat("<exponentialcms_meta> status ", x$status, "\n", sep = "")
  for (name in c("etag", "schema", "request_id")) {
    if (!is.na(x[[name]])) cat("  ", name, ": ", x[[name]], "\n", sep = "")
  }
  if (length(x$cache_tags) > 0L) cat("  cache_tags: ", paste(x$cache_tags, collapse = " "), "\n", sep = "")
  invisible(x)
}
