test_that("a request carries the client's defaults, the parameters and the headers", {
  client <- exp_client(paste0(base, "/"), language = "ger-DE", image_aliases = c("small", "large"), token = "expk_t")
  requests <- with_answers(function(request) json_response(fixture("page.json")), {
    exp_list_children(client, 2, limit = 1, cursor = "abc", sort = "PUBLISHED", order = "DESC",
                      class = c("article", "folder"), depth = 2)
  })
  request <- requests[[1]]
  expect_match(request$url, "^https://www.example.com/api/content/v1/locations/2/children\\?")
  query <- query_of(request)
  expect_equal(query$lang, "ger-DE")
  expect_equal(query$imageAliases, "small,large")
  expect_equal(query$limit, "1")
  expect_equal(query$cursor, "abc")
  expect_equal(query$sort, "PUBLISHED")
  expect_equal(query$order, "DESC")
  expect_equal(query$class, "article,folder")
  expect_equal(query$depth, "2")
  headers <- httr2::req_get_headers(request, redacted = "reveal")
  expect_equal(headers$Authorization, "Bearer expk_t")
  expect_match(headers$Accept, "application/json")
  expect_match(request$options$useragent, "^exponentialcms-client-r/")
})

test_that("a parameter of the call wins over the client's default, and path parameters are encoded", {
  client <- exp_client(base, language = "ger-DE")
  requests <- with_answers(function(request) json_response(fixture("content.json")), {
    exp_get_content_by_remote_id(client, "a b/c", lang = "eng-GB", if_none_match = "\"v1\"")
    exp_resolve_path(client, "/About-us")
    exp_search(client, "team", class = "article", parent_location_id = 2)
  })
  expect_equal(requests[[1]]$url, paste0(base, "/content/remote/a%20b%2Fc?lang=eng-GB"))
  expect_equal(httr2::req_get_headers(requests[[1]])$`If-None-Match`, "\"v1\"")
  expect_equal(query_of(requests[[2]])$urlAlias, "/About-us")
  expect_equal(query_of(requests[[2]])$path, "/About-us")
  expect_equal(query_of(requests[[3]])$q, "team")
  expect_equal(query_of(requests[[3]])$parentLocationId, "2")
})

test_that("list parameters are sent comma separated, each value checked", {
  client <- exp_client(base)
  requests <- with_answers(function(request) json_response("{}"), {
    exp_access_check(client, c("content/read", "content/edit"))
    exp_access_capabilities(client, c(2, 59))
    expect_error(exp_access_capabilities(client, c(2, 1.5)), "node_ids must be an integer",
                 class = "exponentialcms_invalid_argument")
  })
  expect_length(requests, 2L)
  expect_equal(requests[[1]]$url, paste0(base, "/access/check?functions=content%2Fread,content%2Fedit"))
  expect_equal(requests[[2]]$url, paste0(base, "/access/capabilities?nodeIds=2,59"))
})

test_that("a POST sends its body as JSON, written by the types of the contract", {
  client <- exp_client(base)
  requests <- with_answers(function(request) {
    json_response('{"status":"DONE","contentId":57,"nodeId":59,"version":null}')
  }, {
    result <- exp_editorial_location_move(client, 59, list(newParentNodeId = 2))
    expect_error(exp_editorial_location_move(client, 59), "argument \"body\" is missing")
    expect_error(exp_editorial_location_move(client, 59, list(newParentNodeId = "two")),
                 "newParentNodeId must be an integer", class = "exponentialcms_invalid_argument")
    expect_error(exp_editorial_location_move(client, 59, list(colour = "red")), "colour is not a member",
                 class = "exponentialcms_invalid_argument")
  })
  expect_length(requests, 1L)
  request <- requests[[1]]
  expect_equal(request$method, "POST")
  expect_equal(request$url, paste0(base, "/editorial/locations/59/move"))
  expect_equal(request$body$type, "raw")
  expect_equal(request$body$content_type, "application/json")
  expect_equal(rawToChar(request$body$data), '{"newParentNodeId":2}')
  expect_equal(result$status, "DONE")
  expect_null(result$version)
  expect_true(exp_check("EditorialContentResult", unclass(result)))
})

test_that("an optional body goes in body =, and a problem answer to it is an api error", {
  client <- exp_client(base)
  requests <- with_answers(function(request) {
    json_response('{"type":"about:blank","title":"Forbidden","status":403,"code":"forbidden"}', status = 403L)
  }, {
    error <- tryCatch(exp_editorial_location_remove(client, 59, body = list(moveToTrash = FALSE)),
                      exponentialcms_error = function(e) e)
    expect_error(exp_get_version(client, body = list()), "no parameter body",
                 class = "exponentialcms_invalid_argument")
  })
  expect_equal(requests[[1]]$method, "DELETE")
  expect_equal(rawToChar(requests[[1]]$body$data), '{"moveToTrash":false}')
  expect_s3_class(error, "exponentialcms_api_error")
  expect_equal(error$status, 403L)
  expect_equal(error$code, "forbidden")
})

test_that("exp_call takes the operationId and the names of the contract", {
  requests <- with_answers(function(request) json_response(fixture("page.json")), {
    exp_call(exp_client(base), "listChildren", locationId = 5, imageAliases = "small")
  })
  expect_equal(requests[[1]]$url, paste0(base, "/locations/5/children?imageAliases=small"))
})

test_that("arguments are checked against the contract before anything is sent", {
  client <- exp_client(base)
  requests <- with_answers(function(request) stop("nothing is sent"), {
    expect_error(exp_list_children(client, 2, depth = 11), "depth must be at most 10",
                 class = "exponentialcms_invalid_argument")
    expect_error(exp_list_children(client, 2, limit = 0), "limit must be at least 1",
                 class = "exponentialcms_invalid_argument")
    expect_error(exp_list_children(client, 2, sort = "SIZE"), "sort must be one of PATH",
                 class = "exponentialcms_invalid_argument")
    expect_error(exp_get_content(client, 1.5), "content_id must be an integer",
                 class = "exponentialcms_invalid_argument")
    expect_error(exp_get_content(client, 57, colour = "red"), "no parameter colour",
                 class = "exponentialcms_invalid_argument")
    expect_error(exp_call(client, "get_content"), "content_id is required",
                 class = "exponentialcms_invalid_argument")
    expect_error(exp_call(client, "no_such_operation"), "no operation",
                 class = "exponentialcms_invalid_argument")
    expect_error(exp_call(list(), "get_version"), "not an exp_client", class = "exponentialcms_error")
  })
  expect_length(requests, 0L)
  expect_error(exp_client("ftp://example.com"), "not an http or https address")
})

test_that("the meta of an answer has its headers", {
  with_answers(function(request) {
    json_response(fixture("version.json"), headers = list(
      ETag = "\"v1\"", `X-Exponential-Schema` = exp_schema_hash(),
      `X-Exponential-Cache-Tags` = "content-57, location-59", `X-Request-Id` = "req-1",
      `X-RateLimit-Remaining` = "99"
    ))
  }, {
    version <- exp_get_version(exp_client(base))
  })
  meta <- exp_meta(version)
  expect_s3_class(meta, "exponentialcms_meta")
  expect_equal(meta$status, 200L)
  expect_equal(meta$etag, "\"v1\"")
  expect_equal(meta$cache_tags, c("content-57", "location-59"))
  expect_equal(meta$request_id, "req-1")
  expect_equal(meta$rate_limit_remaining, 99L)
  expect_true(is.na(meta$retry_after))
  expect_true(exp_schema_matches(version))
  expect_output(print(meta), "status 200")
})
