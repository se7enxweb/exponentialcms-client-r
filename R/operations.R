# One exported function for every operation of the contract. Each one is exp_call() with the operation's required
# parameters as named arguments; the optional parameters go in `...` by their snake_case name. A test checks that
# every operation of R/generated.R has its function here, so a new operation of the contract fails CI until it has.

#' Read a content
#'
#' `exp_get_content()` reads a content by its id (`GET /content/{contentId}`), `exp_get_content_by_remote_id()` by
#' its remote id (`GET /content/remote/{remoteId}`), `exp_get_location()` the content of a location
#' (`GET /locations/{locationId}`) and `exp_resolve_path()` the content at a URL alias of the site, e.g.
#' `"/About-us"` (`GET /resolve`). `exp_resolve_path()` sends the alias as `urlAlias` and as `path`: a current kernel
#' takes `urlAlias` when both are there, and an older one, which asks for `path`, still answers.
#'
#' @param client An [exp_client()].
#' @param content_id The content object id.
#' @param remote_id The remote id of a content.
#' @param location_id The location (node) id.
#' @param url_alias A URL alias of the site (`"/"` is the root of the siteaccess).
#' @param ... Optional parameters: `lang` (the translation to read, e.g. `"eng-GB"`; default the client's
#'   `language`), `image_aliases` (the image aliases each image field lists; default the client's), `if_none_match`
#'   (the `etag` of an earlier [exp_meta()]: when the content is unchanged the call signals
#'   `exponentialcms_not_modified`).
#' @return The content: a list of class `exponentialcms_content` with `id`, `remoteId`, `classIdentifier`, `name`,
#'   `language`, `published`, `modified`, `location`, `url`, ... and `fields`, keyed by the attribute identifier
#'   (see [exp_field()]). Its [exp_meta()] is an attribute.
#' @examples
#' \dontrun{
#' client <- exp_client("https://www.example.com/api/content/v1", language = "eng-GB")
#' content <- exp_get_content(client, 57)
#' content$name
#' exp_field(content, "intro")$text
#' exp_resolve_path(client, "/About-us")$id
#'
#' # revalidate: signals exponentialcms_not_modified when nothing changed
#' tryCatch(
#'   exp_get_content(client, 57, if_none_match = exp_meta(content)$etag),
#'   exponentialcms_not_modified = function(e) content
#' )
#' }
#' @export
exp_get_content <- function(client, content_id, ...) {
  exp_call(client, "get_content", content_id = content_id, ...)
}

#' @rdname exp_get_content
#' @export
exp_get_content_by_remote_id <- function(client, remote_id, ...) {
  exp_call(client, "get_content_by_remote_id", remote_id = remote_id, ...)
}

#' @rdname exp_get_content
#' @export
exp_get_location <- function(client, location_id, ...) {
  exp_call(client, "get_location", location_id = location_id, ...)
}

#' @rdname exp_get_content
#' @export
exp_resolve_path <- function(client, url_alias, ...) {
  exp_call(client, "resolve_path", url_alias = url_alias, path = url_alias, ...)
}

#' List and search content
#'
#' `exp_list_children()` lists the content below a location, a page at a time
#' (`GET /locations/{locationId}/children`); `exp_search()` searches the full text (`GET /search`). Both answer a
#' page; [exp_items_df()] makes a data frame of it, [exp_children_df()] and [exp_search_df()] do both at once and
#' [exp_all_children()] follows the cursors through every page.
#'
#' @param client An [exp_client()].
#' @param location_id The location (node) id.
#' @param q The words to search for.
#' @param ... Optional parameters. Both: `lang`, `image_aliases`, `limit` (items per page), `offset` (items to
#'   skip), `cursor` (the `nextCursor` of the page before, instead of `offset`), `class` (class identifiers: only
#'   these; a character vector or one comma separated string). `exp_list_children()`: `sort` (`"PATH"`,
#'   `"PUBLISHED"`, `"MODIFIED"`, `"SECTION"`, `"DEPTH"`, `"CLASS_IDENTIFIER"`, `"CLASS_NAME"`, `"PRIORITY"`,
#'   `"NAME"` or `"NODE_ID"`; default the sorting of the parent location), `order` (`"ASC"` or `"DESC"`), `depth`
#'   (1 to 10, default 1). `exp_search()`: `parent_location_id` (only items below this location).
#' @return A page: a list of class `exponentialcms_page` with `items` (the contents), `total`, `limit`, `offset`,
#'   `nextCursor` (`NULL` on the last page) and `links`. `as.data.frame()` makes a data frame of its items.
#' @examples
#' \dontrun{
#' client <- exp_client("https://www.example.com/api/content/v1")
#' page <- exp_list_children(client, 2, limit = 10, sort = "PUBLISHED", order = "DESC")
#' page$total
#' as.data.frame(page)
#' exp_search(client, "team", class = c("article", "blog_post"), parent_location_id = 2)
#' }
#' @export
exp_list_children <- function(client, location_id, ...) {
  exp_call(client, "list_children", location_id = location_id, ...)
}

#' @rdname exp_list_children
#' @export
exp_search <- function(client, q, ...) {
  exp_call(client, "search", q = q, ...)
}

#' Content classes
#'
#' `exp_list_classes()` lists every content class the API exposes (`GET /classes`); `exp_get_class()` reads one by
#' its identifier (`GET /classes/{identifier}`), with its fields.
#'
#' @param client An [exp_client()].
#' @param identifier A class identifier, e.g. `"article"`.
#' @param ... Optional parameters (none in this version of the contract).
#' @return `exp_list_classes()`: a list of class `exponentialcms_class_list` with `items` and `schemaHash`;
#'   `as.data.frame()` makes a data frame of its classes. `exp_get_class()`: a class (`identifier`, `name`,
#'   `container`, `fields` ...).
#' @examples
#' \dontrun{
#' client <- exp_client("https://www.example.com/api/content/v1")
#' as.data.frame(exp_list_classes(client))
#' article <- exp_get_class(client, "article")
#' vapply(article$fields, `[[`, "", "identifier")
#' }
#' @export
exp_list_classes <- function(client, ...) {
  exp_call(client, "list_classes", ...)
}

#' @rdname exp_list_classes
#' @export
exp_get_class <- function(client, identifier, ...) {
  exp_call(client, "get_class", identifier = identifier, ...)
}

#' The installation's API
#'
#' `exp_get_version()` answers the API version, the kernel version and the schema hashes (`GET /version`);
#' `exp_get_openapi_document()` the installation's whole OpenAPI document (`GET /openapi.json`), with the schemas of
#' its own classes.
#'
#' @param client An [exp_client()].
#' @param ... Optional parameters (none in this version of the contract).
#' @return A list: the decoded JSON.
#' @examples
#' \dontrun{
#' client <- exp_client("https://www.example.com/api/content/v1")
#' version <- exp_get_version(client)
#' version$kernel
#' identical(version$schemaHash, exp_schema_hash())
#' }
#' @export
exp_get_version <- function(client, ...) {
  exp_call(client, "get_version", ...)
}

#' @rdname exp_get_version
#' @export
exp_get_openapi_document <- function(client, ...) {
  exp_call(client, "get_open_api_document", ...)
}

# The exported function of each operation, by the operation's function name: these, written by hand, and those of
# R/generated-operations.R.
exp_operation_functions <- c(
  exp_generated_operation_functions,
  get_content = "exp_get_content",
  get_content_by_remote_id = "exp_get_content_by_remote_id",
  get_location = "exp_get_location",
  resolve_path = "exp_resolve_path",
  list_children = "exp_list_children",
  search = "exp_search",
  list_classes = "exp_list_classes",
  get_class = "exp_get_class",
  get_version = "exp_get_version",
  get_open_api_document = "exp_get_openapi_document"
)
