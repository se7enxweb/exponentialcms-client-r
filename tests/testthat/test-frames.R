two_pages <- function(request) {
  page <- jsonlite::parse_json(fixture("page.json"))
  if (identical(query_of(request)$cursor, "ZXhwOjk=")) {
    page$nextCursor <- NULL
    page$items <- page$items[1]
  }
  json_response(jsonlite::toJSON(page, auto_unbox = TRUE, null = "null"))
}

test_that("every child is read through the cursors", {
  requests <- with_answers(two_pages, {
    frame <- exp_all_children(exp_client(base), 2, limit = 2, tibble = FALSE)
  })
  expect_length(requests, 2L)
  expect_null(query_of(requests[[1]])$cursor)
  expect_equal(query_of(requests[[2]])$cursor, "ZXhwOjk=")
  expect_equal(nrow(frame), 3L)
  expect_equal(frame$id, c(57, 58, 57))
  expect_error(exp_all_children(exp_client(base), 2, offset = 5), class = "exponentialcms_invalid_argument")
})

test_that("each child is handed to a function, up to max_items", {
  names <- character()
  with_answers(two_pages, {
    count <- exp_each_child(exp_client(base), 2, function(item) names <<- c(names, item$name))
    limited <- exp_each_child(exp_client(base), 2, function(item) NULL, max_items = 1)
  })
  expect_equal(count, 3)
  expect_equal(names, c("Hello", "Second", "Hello"))
  expect_equal(limited, 1)
})

test_that("a page of children or of search results is a data frame or a tibble", {
  with_answers(function(request) json_response(fixture("page.json")), {
    frame <- exp_children_df(exp_client(base), 2, tibble = FALSE)
    found <- exp_search_df(exp_client(base), "hello", tibble = TRUE)
  })
  expect_identical(class(frame), "data.frame")
  expect_equal(attr(frame, "total"), 42L)
  expect_equal(attr(frame, "nextCursor"), "ZXhwOjk=")
  if (requireNamespace("tibble", quietly = TRUE)) expect_s3_class(found, "tbl_df")
  expect_equal(nrow(found), 2L)
})

test_that("an empty page is a data frame without rows", {
  page <- structure(list(items = list(), total = 0L), class = c("exponentialcms_page", "list"))
  frame <- as.data.frame(page)
  expect_equal(nrow(frame), 0L)
  expect_true(all(c("id", "name", "published", "fields") %in% names(frame)))
})

test_that("the class list is a data frame", {
  with_answers(function(request) json_response(fixture("classes.json")), {
    classes <- exp_list_classes(exp_client(base))
  })
  expect_s3_class(classes, "exponentialcms_class_list")
  frame <- as.data.frame(classes)
  expect_equal(frame$identifier, c("article", "folder"))
  expect_equal(frame$description, c(NA, "A folder."))
  expect_equal(frame$fieldCount, c(1L, 0L))
  expect_equal(frame$fields[[1]][[1]]$identifier, "title")
  expect_s3_class(exp_items_df(classes, tibble = FALSE), "data.frame")
})
