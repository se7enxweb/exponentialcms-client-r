#' Check a value against a schema of the contract
#'
#' Does a decoded value follow a schema of the contract? Properties the schema does not name are allowed (a newer
#' installation may send more), and so are enum values this client does not know.
#'
#' @param schema The name of a schema, e.g. `"ContentPage"` (see [exp_schemas()]).
#' @param value A value a call answered.
#' @return `TRUE`, or `FALSE` with the attribute `problem` saying where the value does not follow the schema.
#' @examples
#' exp_check("PageLinks", list(self = "https://www.example.com/api/content/v1/locations/2/children"))
#' exp_check("PageLinks", list(self = 1))
#' @export
exp_check <- function(schema, value) {
  if (is.null(.exp_schemas[[schema]])) {
    return(structure(FALSE, problem = paste0("no schema ", schema)))
  }
  problem <- exp_check_type(list(kind = "ref", name = schema), value, schema)
  if (is.null(problem)) TRUE else structure(FALSE, problem = problem)
}

exp_is_object <- function(value) {
  is.list(value) && (length(value) == 0L || !is.null(names(value)))
}

# NULL when the value follows the type, otherwise where it does not.
exp_check_type <- function(type, value, path) {
  kind <- type$kind
  if (kind == "null") {
    if (is.null(value)) return(NULL)
    return(exp_check_type(type$of, value, path))
  }
  if (is.null(value)) return(paste0(path, " is null"))
  scalar <- function(test) length(value) == 1L && !is.list(value) && test(value)
  if (kind == "integer") {
    if (!scalar(function(v) is.numeric(v) && !is.na(v) && v == round(v))) return(paste0(path, " is not an integer"))
  } else if (kind == "number") {
    if (!scalar(is.numeric)) return(paste0(path, " is not a number"))
  } else if (kind == "boolean") {
    if (!scalar(is.logical)) return(paste0(path, " is not a boolean"))
  } else if (kind %in% c("string", "datetime", "enum")) {
    # an enum of an answer is open: a newer installation may send a value this client does not know
    if (!scalar(is.character)) return(paste0(path, " is not a string"))
  } else if (kind == "map") {
    if (!exp_is_object(value)) return(paste0(path, " is not an object"))
  } else if (kind == "list") {
    if (!is.list(value) || !is.null(names(value))) return(paste0(path, " is not a list"))
    for (index in seq_along(value)) {
      problem <- exp_check_type(type$of, value[[index]], paste0(path, "[", index, "]"))
      if (!is.null(problem)) return(problem)
    }
  } else if (kind == "ref") {
    schema <- .exp_schemas[[type$name]]
    if (schema$kind == "alias") return(exp_check_type(schema$type, value, path))
    if (schema$kind == "enum") return(exp_check_type(list(kind = "enum"), value, path))
    if (!exp_is_object(value)) return(paste0(path, " is not an object (", type$name, ")"))
    for (field in schema$fields) {
      present <- field$name %in% names(value)
      if (!present && isTRUE(field$required) && field$type$kind != "null") {
        return(paste0(path, "$", field$name, " is missing (", type$name, ")"))
      }
      if (present) {
        problem <- exp_check_type(field$type, value[[field$name]], paste0(path, "$", field$name))
        if (!is.null(problem)) return(problem)
      }
    }
  }
  NULL
}
