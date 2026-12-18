#' A client of an Exponential installation
#'
#' Makes the client every call takes: the address of the content REST API and the defaults of every request.
#'
#' @param base_url The API, e.g. `"https://www.example.com/api/content/v1"`.
#' @param language The translation every request reads unless it sets `lang` (e.g. `"eng-GB"`); `NULL` for the
#'   siteaccess languages in order.
#' @param image_aliases The image aliases every request lists unless it sets `image_aliases`: a character vector or
#'   one comma separated string.
#' @param token A personal API key (`expk_...`) or an OAuth2 access token, sent as `Authorization: Bearer`; without
#'   one the requests run as the anonymous user.
#' @param timeout Seconds a request may take.
#' @param user_agent The `User-Agent`; default `exponentialcms-client-r/<version>`.
#' @return An `exponentialcms_client`.
#' @examples
#' client <- exp_client("https://www.example.com/api/content/v1", language = "eng-GB")
#' client
#' @export
exp_client <- function(base_url, language = NULL, image_aliases = NULL, token = NULL, timeout = 30,
                       user_agent = NULL) {
  if (!is.character(base_url) || length(base_url) != 1L || is.na(base_url)) {
    stop("exp_client: base_url is one string", call. = FALSE)
  }
  base <- sub("/+$", "", trimws(base_url))
  if (!grepl("^https?://[^/]+", base)) {
    stop("exp_client: base_url is not an http or https address: ", base_url, call. = FALSE)
  }
  if (!is.null(image_aliases)) {
    image_aliases <- paste(image_aliases, collapse = ",")
  }
  if (!is.numeric(timeout) || length(timeout) != 1L || is.na(timeout) || timeout <= 0) {
    stop("exp_client: timeout is a number of seconds", call. = FALSE)
  }
  structure(
    list(
      base_url = base,
      language = language,
      image_aliases = image_aliases,
      token = token,
      timeout = timeout,
      user_agent = if (is.null(user_agent)) exp_user_agent() else user_agent
    ),
    class = "exponentialcms_client"
  )
}

#' @export
print.exponentialcms_client <- function(x, ...) {
  cat("<exponentialcms_client> ", x$base_url, "\n", sep = "")
  if (!is.null(x$language)) cat("  language:      ", x$language, "\n", sep = "")
  if (!is.null(x$image_aliases)) cat("  image aliases: ", x$image_aliases, "\n", sep = "")
  cat("  token:         ", if (is.null(x$token) || identical(x$token, "")) "none" else "set", "\n", sep = "")
  invisible(x)
}

exp_user_agent <- function() {
  paste0("exponentialcms-client-r/", utils::packageVersion("exponentialcms"))
}

#' The contract this client was generated from
#'
#' `exp_schema_hash()` is the schema hash of the kernel contract this client was generated from: an installation
#' sends its own as `X-Exponential-Schema` (see [exp_meta()]). `exp_schemas()` and `exp_operations()` are the
#' contract as data: every schema with its fields, every operation with its parameters.
#'
#' @return `exp_schema_hash()`: a string. `exp_schemas()`: a named list of schemas. `exp_operations()`: a named
#'   list of operations, by function name (`list_children` ...).
#' @examples
#' exp_schema_hash()
#' names(exp_operations())
#' vapply(exp_schemas()$ContentPage$fields, `[[`, "", "name")
#' @export
exp_schema_hash <- function() {
  .exp_schema_hash
}

#' @rdname exp_schema_hash
#' @export
exp_schemas <- function() {
  .exp_schemas
}

#' @rdname exp_schema_hash
#' @export
exp_operations <- function() {
  .exp_operations
}

exp_find_operation <- function(operation) {
  if (!is.character(operation) || length(operation) != 1L) {
    exp_abort("invalid", "the operation is one string")
  }
  op <- .exp_operations[[operation]]
  if (is.null(op)) {
    for (candidate in .exp_operations) {
      if (identical(candidate$id, operation)) return(candidate)
    }
    exp_abort("invalid", paste0("no operation ", operation))
  }
  op
}

#' Run an operation of the contract
#'
#' Every operation of the contract can be run by its function name (`"list_children"`) or its operationId
#' (`"listChildren"`), with every parameter by name. The functions [exp_get_content()], [exp_list_children()] ...
#' call this. The arguments are checked against the contract (types, enums, ranges) before anything is sent.
#'
#' @param client An [exp_client()].
#' @param operation The function name or the operationId of an operation (see [exp_operations()]).
#' @param ... The parameters, by their snake_case name (`location_id`, `limit`, `image_aliases`, `if_none_match`
#'   ...) or by their name in the contract (`locationId`). A character vector for `image_aliases` or `class` is sent
#'   comma separated, and so is a vector for a list parameter of the contract (`functions`, `node_ids` ...). `body`
#'   is the request body of an operation that has one (POST, PUT, PATCH, DELETE): a named list with the names of the
#'   API, written as JSON by the types of the contract.
#' @return The decoded JSON as a list (JSON `null` is `NULL`), with the answer's [exp_meta()] as an attribute. A
#'   [ContentPage][exp_items_df()] has the class `exponentialcms_page`, a class list `exponentialcms_class_list`, a
#'   content `exponentialcms_content`.
#'
#'   An answer that is not a success signals a condition of class `exponentialcms_error` (see
#'   [exponentialcms_error]); 304 to `if_none_match` signals `exponentialcms_not_modified`.
#' @examples
#' \dontrun{
#' client <- exp_client("https://www.example.com/api/content/v1")
#' exp_call(client, "listChildren", location_id = 2, limit = 10)
#' }
#' @export
exp_call <- function(client, operation, ...) {
  if (!inherits(client, "exponentialcms_client")) {
    exp_abort("invalid", "client is not an exp_client()")
  }
  op <- exp_find_operation(operation)
  request <- exp_build_request(client, op, list(...))
  response <- tryCatch(
    httr2::req_perform(request),
    error = function(e) {
      exp_abort("transport", paste0(op$id, ": ", conditionMessage(e)), operation = op$id, parent = e)
    }
  )
  exp_read_response(op, response)
}

exp_invalid <- function(op, message) {
  exp_abort("invalid", paste0(op$method, ": ", message), operation = op$id)
}

exp_is_integer <- function(value) {
  is.numeric(value) && length(value) == 1L && !is.na(value) && is.finite(value) && value == round(value)
}

# The text a parameter is sent as.
exp_param_text <- function(op, param, value) {
  kind <- param$type$kind
  name <- param$name
  if (kind == "list") {
    # style form, explode false: the values percent-encoded, comma separated (the answer is encoded already)
    if (length(value) < 1L || anyNA(value)) exp_invalid(op, paste0(name, " must be a vector of values"))
    item <- param
    item$type <- param$type$of
    texts <- vapply(as.list(value), function(entry) exp_encode(exp_param_text(op, item, entry)), character(1))
    return(paste(texts, collapse = ","))
  }
  if (kind == "integer") {
    if (!exp_is_integer(value)) exp_invalid(op, paste0(name, " must be an integer"))
    if (!is.null(param$minimum) && value < param$minimum) {
      exp_invalid(op, paste0(name, " must be at least ", param$minimum))
    }
    if (!is.null(param$maximum) && value > param$maximum) {
      exp_invalid(op, paste0(name, " must be at most ", param$maximum))
    }
    return(sprintf("%.0f", value))
  }
  if (kind == "number") {
    if (!is.numeric(value) || length(value) != 1L || is.na(value)) exp_invalid(op, paste0(name, " must be a number"))
    return(format(value, scientific = FALSE, digits = 15))
  }
  if (kind == "boolean") {
    if (!is.logical(value) || length(value) != 1L || is.na(value)) exp_invalid(op, paste0(name, " must be TRUE or FALSE"))
    return(if (value) "true" else "false")
  }
  if (kind == "enum") {
    allowed <- .exp_schemas[[param$type$name]]$values
    if (!is.character(value) || length(value) != 1L || !(value %in% allowed)) {
      exp_invalid(op, paste0(name, " must be one of ", paste(allowed, collapse = ", ")))
    }
    return(value)
  }
  if (is.numeric(value) && length(value) == 1L && !is.na(value)) {
    return(format(value, scientific = FALSE, digits = 15))
  }
  if (!is.character(value) || length(value) < 1L || anyNA(value)) {
    exp_invalid(op, paste0(name, " must be a string"))
  }
  paste(value, collapse = ",")
}

exp_encode <- function(text) {
  utils::URLencode(text, reserved = TRUE)
}

exp_build_request <- function(client, op, args) {
  if (length(args) > 0L && (is.null(names(args)) || any(names(args) == ""))) {
    exp_invalid(op, "every parameter is given by name")
  }
  known <- if (is.null(op$body)) character() else "body"
  values <- list()
  for (param in op$params) {
    known <- c(known, param$name, param$wire)
    value <- args[[param$name]]
    if (is.null(value)) value <- args[[param$wire]]
    if (is.null(value) && param$name == "lang") value <- client$language
    if (is.null(value) && param$name == "image_aliases") value <- client$image_aliases
    if (is.null(value)) {
      if (isTRUE(param$required)) exp_invalid(op, paste0(param$name, " is required"))
    } else {
      values[[param$name]] <- exp_param_text(op, param, value)
    }
  }
  unknown <- setdiff(names(args), known)
  if (length(unknown) > 0L) {
    exp_invalid(op, paste0("no parameter ", paste(unknown, collapse = ", ")))
  }
  path <- vapply(op$segments, function(segment) {
    if (is.list(segment)) exp_encode(values[[segment$param]]) else segment
  }, character(1))
  url <- paste0(client$base_url, "/", paste(path, collapse = "/"))
  query <- character()
  headers <- list(Accept = "application/json, application/problem+json")
  if (!is.null(client$token) && !identical(client$token, "")) {
    headers$Authorization <- paste("Bearer", client$token)
  }
  for (param in op$params) {
    value <- values[[param$name]]
    if (is.null(value)) next
    if (param$location == "query") {
      text <- if (param$type$kind == "list") value else exp_encode(value)
      query <- c(query, paste0(exp_encode(param$wire), "=", text))
    } else if (param$location == "header") {
      headers[[param$wire]] <- value
    }
  }
  if (length(query) > 0L) url <- paste0(url, "?", paste(query, collapse = "&"))
  request <- httr2::request(url)
  request <- httr2::req_user_agent(request, client$user_agent)
  request <- do.call(httr2::req_headers, c(list(request), headers))
  request <- httr2::req_timeout(request, client$timeout)
  if (!is.null(op$http_method) && op$http_method != "GET") {
    request <- httr2::req_method(request, op$http_method)
  }
  if (!is.null(op$body)) {
    if (is.null(args$body)) {
      if (isTRUE(op$body$required)) exp_invalid(op, "body is required")
    } else {
      request <- httr2::req_body_raw(request, exp_body_json(op, args$body), type = "application/json")
    }
  }
  httr2::req_error(request, is_error = function(response) FALSE)
}

# The JSON text of a request body, written by the type the contract gives it: a named list by the names of the API.
exp_body_json <- function(op, body) {
  if (!is.list(body)) exp_invalid(op, "body must be a named list")
  value <- tryCatch(
    exp_body_value(op$body$type, body, "body"),
    exponentialcms_body = function(e) exp_invalid(op, conditionMessage(e))
  )
  as.character(jsonlite::toJSON(value, auto_unbox = TRUE, null = "null", na = "null", digits = NA))
}

exp_body_problem <- function(message) {
  stop(structure(class = c("exponentialcms_body", "error", "condition"), list(message = message, call = NULL)))
}

exp_body_scalar <- function(value, path, ok, what) {
  if (length(value) != 1L || is.list(value) || is.na(value) || !ok) exp_body_problem(paste0(path, " must be ", what))
  value
}

# A value of a request body as jsonlite writes it with auto_unbox: a list of the contract is an unnamed list (an
# array, even of one value), an object a named list, a scalar a vector of length one; NULL is null.
exp_body_value <- function(type, value, path) {
  kind <- type$kind
  if (kind == "null") {
    if (is.null(value)) return(NULL)
    return(exp_body_value(type$of, value, path))
  }
  if (is.null(value)) exp_body_problem(paste0(path, " must not be NULL"))
  switch(kind,
    integer = exp_body_scalar(value, path, exp_is_integer(value), "an integer"),
    number = exp_body_scalar(value, path, is.numeric(value), "a number"),
    boolean = exp_body_scalar(value, path, is.logical(value), "TRUE or FALSE"),
    string = , datetime = , enum = exp_body_scalar(value, path, is.character(value), "a string"),
    map = , any = value,
    list = {
      items <- as.list(value)
      out <- vector("list", length(items))
      for (index in seq_along(items)) {
        item <- exp_body_value(type$of, items[[index]], paste0(path, "[", index, "]"))
        if (!is.null(item)) out[[index]] <- item
      }
      unname(out)
    },
    ref = {
      schema <- .exp_schemas[[type$name]]
      if (schema$kind == "alias") return(exp_body_value(schema$type, value, path))
      if (schema$kind == "enum") return(exp_body_scalar(value, path, is.character(value), "a string"))
      if (!is.list(value) || (length(value) > 0L && (is.null(names(value)) || any(names(value) == "")))) {
        exp_body_problem(paste0(path, " must be a named list (", type$name, ")"))
      }
      members <- vapply(schema$fields, `[[`, "", "name")
      unknown <- setdiff(names(value), members)
      if (length(unknown) > 0L) {
        exp_body_problem(paste0(path, ": ", paste(unknown, collapse = ", "), " is not a member of ", type$name))
      }
      out <- structure(list(), names = character())
      for (field in schema$fields) {
        if (!(field$name %in% names(value))) {
          if (isTRUE(field$required) && field$type$kind != "null") {
            exp_body_problem(paste0(path, "$", field$name, " is required (", type$name, ")"))
          }
          next
        }
        member <- exp_body_value(field$type, value[[field$name]], paste0(path, "$", field$name))
        out[field$name] <- list(member)
      }
      out
    },
    exp_body_problem(paste0(path, " has a type the client does not know"))
  )
}

exp_read_response <- function(op, response) {
  status <- httr2::resp_status(response)
  meta <- exp_new_meta(status, httr2::resp_headers(response))
  body <- if (httr2::resp_has_body(response)) httr2::resp_body_string(response, encoding = "UTF-8") else ""
  if (status == 304L) {
    exp_abort("not_modified", paste0(op$id, ": not modified (304)"), operation = op$id, status = 304L,
              meta = meta)
  }
  if (status >= 200L && status < 300L) {
    value <- tryCatch(
      jsonlite::parse_json(body, simplifyVector = FALSE),
      error = function(e) {
        exp_abort("decode", paste0(op$id, ": the answer is not JSON: ", conditionMessage(e)), operation = op$id,
                  status = status, meta = meta, body = body)
      }
    )
    return(exp_classify(op, value, meta))
  }
  problem <- tryCatch(jsonlite::parse_json(body, simplifyVector = FALSE), error = function(e) NULL)
  if (is.list(problem) && !is.null(problem$code) && !is.null(problem$title)) {
    detail <- problem$detail
    message <- paste0(op$id, " ", status, " ", problem$code, ": ", if (is.null(detail)) problem$title else detail)
    exp_abort("api", message, operation = op$id, status = status, meta = meta, problem = problem,
              code = problem$code, title = problem$title, detail = detail, request_id = problem$requestId,
              retry_after = meta$retry_after)
  }
  exp_abort("status", paste0(op$id, " answered ", status), operation = op$id, status = status, meta = meta,
            body = body, retry_after = meta$retry_after)
}

exp_result_schema <- function(type) {
  while (type$kind == "null") type <- type$of
  if (type$kind != "ref") return(NULL)
  name <- type$name
  repeat {
    schema <- .exp_schemas[[name]]
    if (is.null(schema) || schema$kind != "alias" || schema$type$kind != "ref") return(name)
    name <- schema$type$name
  }
}

exp_classify <- function(op, value, meta) {
  class_name <- switch(exp_result_schema(op$result) %||% "",
    ContentPage = "exponentialcms_page",
    Content = "exponentialcms_content",
    ContentBase = "exponentialcms_content",
    ContentClassList = "exponentialcms_class_list",
    ContentClass = "exponentialcms_class",
    Version = "exponentialcms_version",
    NULL
  )
  if (is.list(value) && !is.null(class_name)) class(value) <- c(class_name, "list")
  attr(value, "exponentialcms_meta") <- meta
  value
}

`%||%` <- function(x, y) if (is.null(x)) y else x

#' @export
print.exponentialcms_page <- function(x, ...) {
  cat("<exponentialcms_page> ", length(x$items), " of ", x$total, " items", sep = "")
  if (!is.null(x$nextCursor)) cat(", more after cursor ", x$nextCursor, sep = "")
  cat("\n")
  if (length(x$items) > 0L) print(exp_items_df(x, tibble = FALSE)[, c("id", "name", "classIdentifier")])
  invisible(x)
}

#' @export
print.exponentialcms_content <- function(x, ...) {
  cat("<exponentialcms_content> ", x$id, " ", x$name, " (", x$classIdentifier, ", ", x$language, ")\n", sep = "")
  if (length(x$fields) > 0L) cat("  fields: ", paste(names(x$fields), collapse = ", "), "\n", sep = "")
  invisible(x)
}
