# The answers of tests/testthat/mocks/ (httptest2): a request without query parameters reads the file of its path.

test_that("the version is read", {
  httptest2::with_mock_dir("mocks", {
    version <- exp_get_version(exp_client(base))
  })
  expect_s3_class(version, "exponentialcms_version")
  expect_equal(version$kernel, "6.0.15stable")
  expect_equal(unlist(version$apiVersions), 1L)
  expect_true(version$graphql$enabled)
  expect_true(exp_check("Version", version))
})

test_that("a content is read with its fields, and properties newer than the client are kept", {
  httptest2::with_mock_dir("mocks", {
    content <- exp_get_content(exp_client(base), 57)
  })
  expect_s3_class(content, "exponentialcms_content")
  expect_equal(content$name, "About us")
  expect_equal(content$location$urlAlias, "About-us")
  expect_equal(exp_field(content, "intro")$text, "Who we are.")
  expect_equal(unlist(exp_field(content, "tags")), c("company", "team"))
  expect_null(exp_field(content, "image"))
  expect_null(exp_field(content, "noSuchField"))
  expect_equal(content$extra, "a property newer than this client")
  expect_true(exp_check("Content", content))
  expect_output(print(content), "About us")
})

test_that("the children are a page and a data frame", {
  httptest2::with_mock_dir("mocks", {
    page <- exp_list_children(exp_client(base), 2)
  })
  expect_s3_class(page, "exponentialcms_page")
  expect_equal(page$total, 42L)
  expect_equal(page$nextCursor, "ZXhwOjk=")
  frame <- as.data.frame(page)
  expect_s3_class(frame, "data.frame")
  expect_equal(nrow(frame), 2L)
  expect_equal(frame$id, c(57, 58))
  expect_equal(frame$name, c("Hello", "Second"))
  expect_s3_class(frame$published, "POSIXct")
  expect_equal(format(frame$published[[1]], "%Y-%m-%d %H:%M:%S", tz = "UTC"), "2026-12-04 10:00:00")
  expect_equal(frame$locationId, c(59, 59))
  expect_equal(frame$urlAlias[[1]], "news/hello")
  expect_equal(frame$fields[[1]]$image$width, 800L)
  expect_equal(frame$languages[[1]], c("eng-GB", "ger-DE"))
  expect_output(print(page), "2 of 42 items")
})
