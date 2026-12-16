exp_parse_time <- function(x) {
  x <- sub("Z$", "+0000", x)
  x <- sub("([+-][0-9]{2}):([0-9]{2})$", "\\1\\2", x)
  as.POSIXct(strptime(x, "%Y-%m-%dT%H:%M:%OS%z", tz = "UTC"))
}

exp_scalar <- function(items, getter, missing) {
  vapply(items, function(item) {
    value <- getter(item)
    if (is.null(value) || length(value) == 0L) missing else value
  }, missing, USE.NAMES = FALSE)
}

exp_as_frame <- function(frame, tibble) {
  if (isTRUE(tibble) && requireNamespace("tibble", quietly = TRUE)) tibble::as_tibble(frame) else frame
}

exp_want_tibble <- function() {
  isTRUE(getOption("exponentialcms.tibble", TRUE))
}

#' Contents and classes as data frames
#'
#' `exp_items_df()` makes a data frame of the items of a page ([exp_list_children()], [exp_search()]) or of a
#' class list ([exp_list_classes()]): one row per item. `as.data.frame()` does the same and always answers a plain
#' data frame; `exp_items_df()` answers a tibble when the tibble package is installed (unless
#' `options(exponentialcms.tibble = FALSE)` or `tibble = FALSE`).
#'
#' A content row has `id`, `remoteId`, `classIdentifier`, `className`, `name`, `language`, `mainLanguage`,
#' `published` and `modified` (POSIXct, UTC), `ownerId`, `sectionId`, `mainLocationId`, `locationId`, `parentId`,
#' `depth`, `urlAlias`, `url`, `href`, and the list-columns `languages` and `fields` (each item's fields, keyed by
#' the attribute identifier). A class row has `identifier`, `name`, `description`, `container`, `fieldCount`,
#' `schema`, `graphqlType`, `itemsHref` and the list-column `fields`.
#'
#' @param x A page, a class list, or a list of contents.
#' @param tibble `TRUE` for a tibble when the tibble package is installed.
#' @param row.names,optional,... Not used (the arguments of [as.data.frame()]).
#' @return A data frame (or tibble), with zero rows for an empty page.
#' @examples
#' page <- structure(
#'   list(items = list(), total = 0L, limit = 10L, offset = 0L),
#'   class = c("exponentialcms_page", "list")
#' )
#' exp_items_df(page)
#' @export
exp_items_df <- function(x, tibble = exp_want_tibble()) {
  if (inherits(x, "exponentialcms_class_list")) {
    return(exp_as_frame(exp_classes_frame(x$items), tibble))
  }
  items <- if (inherits(x, "exponentialcms_page") || (is.list(x) && !is.null(x$items))) x$items else x
  exp_as_frame(exp_contents_frame(items), tibble)
}

#' @rdname exp_items_df
#' @export
as.data.frame.exponentialcms_page <- function(x, row.names = NULL, optional = FALSE, ...) {
  exp_contents_frame(x$items)
}

#' @rdname exp_items_df
#' @export
as.data.frame.exponentialcms_class_list <- function(x, row.names = NULL, optional = FALSE, ...) {
  exp_classes_frame(x$items)
}

exp_contents_frame <- function(items) {
  items <- unname(items)
  chr <- function(name) exp_scalar(items, function(item) item[[name]], NA_character_)
  int <- function(getter) {
    exp_scalar(items, function(item) {
      value <- getter(item)
      if (is.null(value)) NULL else as.numeric(value)
    }, NA_real_)
  }
  frame <- data.frame(
    id = int(function(item) item$id),
    remoteId = chr("remoteId"),
    classIdentifier = chr("classIdentifier"),
    className = chr("className"),
    name = chr("name"),
    language = chr("language"),
    mainLanguage = chr("mainLanguage"),
    published = exp_parse_time(chr("published")),
    modified = exp_parse_time(chr("modified")),
    ownerId = int(function(item) item$ownerId),
    sectionId = int(function(item) item$sectionId),
    mainLocationId = int(function(item) item$mainLocationId),
    locationId = int(function(item) item$location$id),
    parentId = int(function(item) item$location$parentId),
    depth = int(function(item) item$location$depth),
    urlAlias = exp_scalar(items, function(item) item$location$urlAlias, NA_character_),
    url = chr("url"),
    href = chr("href"),
    stringsAsFactors = FALSE
  )
  frame$languages <- lapply(items, function(item) unlist(item$languages) %||% character())
  frame$fields <- lapply(items, function(item) item$fields %||% list())
  frame
}

exp_classes_frame <- function(items) {
  items <- unname(items)
  chr <- function(name) exp_scalar(items, function(item) item[[name]], NA_character_)
  frame <- data.frame(
    identifier = chr("identifier"),
    name = chr("name"),
    description = chr("description"),
    container = exp_scalar(items, function(item) item$container, NA),
    fieldCount = exp_scalar(items, function(item) length(item$fields), 0L),
    schema = chr("schema"),
    graphqlType = chr("graphqlType"),
    itemsHref = chr("itemsHref"),
    stringsAsFactors = FALSE
  )
  frame$fields <- lapply(items, function(item) item$fields %||% list())
  frame
}

#' Every child of a location, as a data frame
#'
#' `exp_children_df()` and `exp_search_df()` run [exp_list_children()] and [exp_search()] and answer the page as a
#' data frame ([exp_items_df()]), with the page's `total` and `nextCursor` as attributes. `exp_all_children()`
#' follows the cursors through every page (up to `max_items`) and answers one data frame of them all.
#' `exp_each_child()` calls a function for every child, page by page, without keeping them.
#'
#' @param client An [exp_client()].
#' @param location_id The location (node) id.
#' @param q The words to search for.
#' @param ... The optional parameters of [exp_list_children()] or [exp_search()] (`limit` is the page size).
#' @param max_items The most items `exp_all_children()` reads.
#' @param f A function called with each child (a content list); what it answers is not kept.
#' @param tibble `TRUE` for a tibble when the tibble package is installed.
#' @return `exp_children_df()`, `exp_search_df()`, `exp_all_children()`: a data frame (or tibble).
#'   `exp_each_child()`: the number of children, invisibly.
#' @examples
#' \dontrun{
#' client <- exp_client("https://www.example.com/api/content/v1")
#' news <- exp_children_df(client, 2, limit = 25, sort = "PUBLISHED", order = "DESC")
#' news[, c("id", "name", "published")]
#' everything <- exp_all_children(client, 2, class = "article", limit = 100)
#' exp_each_child(client, 2, function(item) cat(item$name, "\n"))
#' }
#' @export
exp_children_df <- function(client, location_id, ..., tibble = exp_want_tibble()) {
  exp_page_frame(exp_list_children(client, location_id, ...), tibble)
}

#' @rdname exp_children_df
#' @export
exp_search_df <- function(client, q, ..., tibble = exp_want_tibble()) {
  exp_page_frame(exp_search(client, q, ...), tibble)
}

exp_page_frame <- function(page, tibble) {
  frame <- exp_items_df(page, tibble = tibble)
  attr(frame, "total") <- page$total
  attr(frame, "nextCursor") <- page$nextCursor
  frame
}

exp_walk_children <- function(client, location_id, args, f, max_items) {
  if ("cursor" %in% names(args) || "offset" %in% names(args)) {
    exp_abort("invalid", "the pages are followed by their cursors: no cursor and no offset")
  }
  cursor <- NULL
  count <- 0
  repeat {
    page <- do.call(exp_list_children, c(list(client, location_id), args, list(cursor = cursor)))
    for (item in page$items) {
      if (count >= max_items) return(count)
      f(item)
      count <- count + 1
    }
    cursor <- page$nextCursor
    if (is.null(cursor) || length(page$items) == 0L) return(count)
  }
}

#' @rdname exp_children_df
#' @export
exp_all_children <- function(client, location_id, ..., max_items = Inf, tibble = exp_want_tibble()) {
  items <- list()
  exp_walk_children(client, location_id, list(...), function(item) items[[length(items) + 1L]] <<- item,
                    max_items)
  exp_as_frame(exp_contents_frame(items), tibble)
}

#' @rdname exp_children_df
#' @export
exp_each_child <- function(client, location_id, f, ..., max_items = Inf) {
  f <- match.fun(f)
  invisible(exp_walk_children(client, location_id, list(...), f, max_items))
}

#' A field of a content
#'
#' @param content A content ([exp_get_content()], or an item of a page).
#' @param name The attribute identifier of the field.
#' @return The field's value as the API sends it (a string, a number, a list ...), or `NULL` when the content has
#'   no such field or it is empty.
#' @examples
#' content <- list(id = 57, fields = list(title = "About us", image = NULL))
#' exp_field(content, "title")
#' exp_field(content, "image")
#' @export
exp_field <- function(content, name) {
  fields <- if (is.list(content)) content$fields else NULL
  if (!is.list(fields)) return(NULL)
  fields[[name]]
}
