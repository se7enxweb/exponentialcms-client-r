#' The conditions of a request
#'
#' Every call signals a condition of class `exponentialcms_error` (which inherits from `error`) when it has no
#' value to answer. Its class says what happened, most specific first:
#'
#' * `exponentialcms_api_error`: an error answer with the problem details of the API (RFC 9457): `code`
#'   (`not_found`, `forbidden`, `rate_limited` ...), `title`, `detail`, `request_id` and the whole `problem`.
#' * `exponentialcms_status_error`: an error answer without problem details (`body`).
#' * `exponentialcms_not_modified`: 304 to `if_none_match`: the copy the caller has is current.
#' * `exponentialcms_decode_error`: a 2xx answer that is not JSON (`body`).
#' * `exponentialcms_transport_error`: no answer: connection, TLS, timeout (`parent` is the error of httr2).
#' * `exponentialcms_invalid_argument`: the call itself is wrong; nothing was sent.
#'
#' Every condition has `kind` (`api`, `status`, `not_modified`, `decode`, `transport`, `invalid`), `operation`
#' (the operationId), `status` (the HTTP status, `NA` without an answer), `retry_after` (seconds, from
#' `Retry-After`, `NA` when the server did not say) and `meta` (the [exp_meta()] of the answer).
#'
#' `exp_is_not_found()` (404), `exp_is_rate_limited()` (429) and `exp_is_unauthorized()` (401 or 403) answer the
#' usual questions about a caught condition.
#'
#' @name exponentialcms_error
#' @param condition A condition caught from a call.
#' @return `TRUE` or `FALSE`.
#' @examples
#' \dontrun{
#' client <- exp_client("https://www.example.com/api/content/v1")
#' content <- tryCatch(
#'   exp_get_content(client, 999),
#'   exponentialcms_error = function(e) {
#'     if (exp_is_not_found(e)) NULL else stop(e)
#'   }
#' )
#' }
NULL

exp_abort <- function(kind, message, operation = NA_character_, status = NA_integer_, meta = NULL, ...) {
  class_name <- switch(kind,
    api = "exponentialcms_api_error",
    status = "exponentialcms_status_error",
    not_modified = "exponentialcms_not_modified",
    decode = "exponentialcms_decode_error",
    transport = "exponentialcms_transport_error",
    invalid = "exponentialcms_invalid_argument"
  )
  fields <- list(...)
  condition <- c(
    list(message = message, call = NULL, kind = kind, operation = operation, status = status, meta = meta,
         not_modified = identical(kind, "not_modified"),
         retry_after = if (is.null(fields$retry_after)) NA_integer_ else fields$retry_after),
    fields[setdiff(names(fields), "retry_after")]
  )
  stop(structure(condition, class = c(class_name, "exponentialcms_error", "error", "condition")))
}

#' @rdname exponentialcms_error
#' @export
exp_is_not_found <- function(condition) {
  inherits(condition, "exponentialcms_error") && identical(as.integer(condition$status), 404L)
}

#' @rdname exponentialcms_error
#' @export
exp_is_rate_limited <- function(condition) {
  inherits(condition, "exponentialcms_error") && identical(as.integer(condition$status), 429L)
}

#' @rdname exponentialcms_error
#' @export
exp_is_unauthorized <- function(condition) {
  inherits(condition, "exponentialcms_error") && isTRUE(as.integer(condition$status) %in% c(401L, 403L))
}
