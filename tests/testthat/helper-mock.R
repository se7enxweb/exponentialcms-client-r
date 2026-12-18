base <- "https://www.example.com/api/content/v1"

fixture <- function(name) {
  paste(readLines(test_path("fixtures", name), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

json_response <- function(body, status = 200L, headers = list()) {
  type <- if (status >= 400L) "application/problem+json" else "application/json"
  httr2::response(
    status_code = status,
    headers = c(list(`Content-Type` = type), headers),
    body = charToRaw(enc2utf8(body))
  )
}

# Runs code with every request answered by answer(request); the requests are kept in seen$requests.
with_answers <- function(answer, code) {
  seen <- new.env()
  seen$requests <- list()
  httr2::with_mocked_responses(function(req) {
    seen$requests[[length(seen$requests) + 1L]] <- req
    answer(req)
  }, code)
  seen$requests
}

# The body a request sends, as text (httr2 keeps a body given as text as a string, one given as bytes as raw).
body_text <- function(request) {
  data <- request$body$data
  if (is.raw(data)) rawToChar(data) else paste(data, collapse = "")
}

query_of <- function(request) {
  httr2::url_parse(request$url)$query
}
