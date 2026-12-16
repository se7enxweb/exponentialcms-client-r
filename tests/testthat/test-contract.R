test_that("the generated contract has its schema hash, its schemas and its operations", {
  expect_match(exp_schema_hash(), "^[0-9a-f]{12}$")
  expect_true(all(c("Content", "ContentPage", "Problem", "Version") %in% names(exp_schemas())))
  expect_setequal(
    names(exp_operations()),
    c("list_classes", "get_class", "get_content_by_remote_id", "get_content", "get_location", "list_children",
      "get_open_api_document", "resolve_path", "search", "get_version")
  )
})

test_that("every operation of the contract has its exported function", {
  functions <- exponentialcms:::exp_operation_functions
  expect_setequal(names(functions), names(exp_operations()))
  exported <- getNamespaceExports("exponentialcms")
  for (name in functions) expect_true(name %in% exported, info = name)
})

test_that("a value is checked against a schema of the contract", {
  page <- jsonlite::parse_json(fixture("page.json"))
  expect_true(exp_check("ContentPage", page))
  page$total <- "many"
  result <- exp_check("ContentPage", page)
  expect_false(result)
  expect_match(attr(result, "problem"), "total is not an integer")
  expect_false(exp_check("NoSuchSchema", list()))
  missing <- exp_check("PageLinks", list(`next` = NULL))
  expect_match(attr(missing, "problem"), "self is missing")
})
