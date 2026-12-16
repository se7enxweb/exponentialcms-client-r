test_that("an error answer with problem details is an exponentialcms_api_error", {
  with_answers(function(request) json_response(fixture("not-found.json"), status = 404L), {
    error <- tryCatch(exp_get_content(exp_client(base), 999), exponentialcms_error = function(e) e)
  })
  expect_s3_class(error, "exponentialcms_api_error")
  expect_s3_class(error, "error")
  expect_equal(error$kind, "api")
  expect_equal(error$status, 404L)
  expect_equal(error$code, "not_found")
  expect_equal(error$title, "Not found")
  expect_equal(error$detail, "No content with the id 999.")
  expect_equal(error$request_id, "req-4711")
  expect_equal(error$operation, "getContent")
  expect_true(exp_is_not_found(error))
  expect_false(exp_is_rate_limited(error))
  expect_false(exp_is_unauthorized(error))
  expect_match(conditionMessage(error), "getContent 404 not_found: No content with the id 999.")
  expect_equal(exp_meta(error)$status, 404L)
})

test_that("an error answer without problem details is an exponentialcms_status_error with Retry-After", {
  with_answers(function(request) {
    httr2::response(status_code = 429L, headers = list(`Retry-After` = "7"), body = charToRaw("slow down"))
  }, {
    error <- tryCatch(exp_get_version(exp_client(base)), exponentialcms_error = function(e) e)
  })
  expect_s3_class(error, "exponentialcms_status_error")
  expect_equal(error$retry_after, 7L)
  expect_equal(error$body, "slow down")
  expect_true(exp_is_rate_limited(error))
})

test_that("304 to If-None-Match is exponentialcms_not_modified", {
  with_answers(function(request) httr2::response(status_code = 304L, headers = list(ETag = "\"v1\"")), {
    expect_error(exp_get_content(exp_client(base), 57, if_none_match = "\"v1\""),
                 class = "exponentialcms_not_modified")
    error <- tryCatch(exp_get_content(exp_client(base), 57, if_none_match = "\"v1\""),
                      exponentialcms_not_modified = function(e) e)
  })
  expect_true(error$not_modified)
  expect_equal(error$meta$etag, "\"v1\"")
})

test_that("a 2xx answer that is not JSON is an exponentialcms_decode_error", {
  with_answers(function(request) json_response("<html>"), {
    expect_error(exp_get_version(exp_client(base)), "not JSON", class = "exponentialcms_decode_error")
  })
})

test_that("no answer is an exponentialcms_transport_error", {
  with_answers(function(request) stop("could not resolve host"), {
    error <- tryCatch(exp_get_version(exp_client(base)), exponentialcms_error = function(e) e)
  })
  expect_s3_class(error, "exponentialcms_transport_error")
  expect_match(conditionMessage(error), "could not resolve host")
  expect_true(is.na(error$status))
})
