# exponentialcms (R)

The R client of the [Exponential](https://github.com/se7enxweb/exponential) content REST API (`/api/content/v1`),
generated from the kernel's headless contract: the OpenAPI 3.1 document every installation serves at
`/api/openapi.json` and the kernel keeps as `share/api/exponential-core.openapi.json` (copied to `schema/`, with its
source commit and schema hash in `schema/SOURCE.json`).

R 4.1 or later, on [httr2](https://httr2.r-lib.org/) and [jsonlite](https://cran.r-project.org/package=jsonlite).
Lists of content become data frames (tibbles when the tibble package is installed), one row per item.

Nothing in `R/generated.R` is written by hand: `scripts/generate.sh` generates it from the contract (every schema
with its fields, every operation with its parameters, the schema hash), and CI fails when the committed file differs
from what the contract generates. The Contract workflow takes the kernel's current contract every day, validates it
as OpenAPI 3.1, regenerates the client and opens a pull request.

## Install

From the GitHub release (the source package `exponentialcms_<version>.tar.gz`):

```r
install.packages(c("httr2", "jsonlite"))
install.packages("https://github.com/se7enxweb/exponentialcms-client-r/releases/download/v0.0.1/exponentialcms_0.0.1.tar.gz",
                 repos = NULL, type = "source")
```

or from the repository with `pak::pak("se7enxweb/exponentialcms-client-r")` or
`remotes::install_github("se7enxweb/exponentialcms-client-r")`. Once the package is on CRAN (submission prepared,
see `cran-comments.md`), `install.packages("exponentialcms")`; once it is on r-universe,
`install.packages("exponentialcms", repos = c("https://se7enxweb.r-universe.dev", "https://cloud.r-project.org"))`.

## Use

```r
library(exponentialcms)

client <- exp_client(
  "https://www.example.com/api/content/v1",
  language = "eng-GB",
  token = Sys.getenv("EXPONENTIAL_API_KEY") # empty: anonymous
)

# a page of children as a data frame: id, name, classIdentifier, published (POSIXct) ... and the list-column fields
news <- exp_children_df(client, 2, limit = 10, sort = "PUBLISHED", order = "DESC")
news[, c("id", "name", "published")]

# every child, through the cursors
everything <- exp_all_children(client, 2, class = "article", limit = 100)

content <- exp_get_content(client, 57)
content$name
exp_field(content, "intro")$text

found <- exp_search_df(client, "team", class = c("article", "blog_post"))
classes <- as.data.frame(exp_list_classes(client))
```

- Every operation of the contract is a function: `exp_get_content()`, `exp_get_content_by_remote_id()`,
  `exp_get_location()`, `exp_resolve_path()`, `exp_list_children()`, `exp_search()`, `exp_list_classes()`,
  `exp_get_class()`, `exp_get_version()`, `exp_get_openapi_document()`. The required parameters are arguments; the
  optional ones go by their snake_case name (`limit`, `offset`, `cursor`, `sort`, `order`, `class`, `depth`, `lang`,
  `image_aliases`, `if_none_match` ...). `exp_call(client, "listChildren", location_id = 2, limit = 10)` runs any
  operation by its name. Arguments are checked against the contract (types, enums, ranges) before anything is sent.
- A call answers the decoded JSON as a list (`NULL` for JSON null). A page (`exp_list_children()`, `exp_search()`)
  has the class `exponentialcms_page`; `as.data.frame()` and `exp_items_df()` make a data frame of it, and
  `exp_children_df()`, `exp_search_df()`, `exp_all_children()` and `exp_each_child()` do it in one step. The class
  list becomes a data frame the same way.
- Errors are conditions of class `exponentialcms_error` (and `error`): `exponentialcms_api_error` with the problem
  details of the API (`code`, `title`, `detail`, `request_id`), `exponentialcms_status_error`,
  `exponentialcms_decode_error`, `exponentialcms_transport_error` and `exponentialcms_invalid_argument`, each with
  `status`, `retry_after` and `meta`. `exp_is_not_found()`, `exp_is_rate_limited()` and `exp_is_unauthorized()`
  answer the usual questions.
- `exp_meta(value)` has the headers of the answer: `etag`, `schema` (`X-Exponential-Schema`), `cache_tags`,
  `request_id`, `rate_limit_remaining`, `retry_after`, `headers`. `exp_schema_matches(value)` compares the server's
  schema hash with `exp_schema_hash()`, the hash this client was generated from.
- ETag: pass `if_none_match = exp_meta(content)$etag`; when the content is unchanged the call signals
  `exponentialcms_not_modified`, and the copy you have is current:

  ```r
  content <- tryCatch(
    exp_get_content(client, 57, if_none_match = exp_meta(content)$etag),
    exponentialcms_not_modified = function(e) content
  )
  ```

- `exp_check("ContentPage", page)` checks a value against a schema of the contract; `exp_schemas()` and
  `exp_operations()` are the contract as data.

## Your own classes

This client covers the kernel's core contract: the operations and value types every installation has. A class's
content comes as `Content` with its fields as JSON values (the list-column `fields` of a data frame). For the schemas
of your site's own classes, `exp_get_openapi_document(client)` answers the installation's whole document, and
`scripts/generate.sh` with `schema/exponential-core.openapi.json` replaced by it generates a client of them.

## r-universe

r-universe builds binaries for Windows, macOS and Linux and a documentation site from the GitHub repository, once
the owner's registry repository `se7enxweb/se7enxweb.r-universe.dev` lists the package in its `packages.json`
(OWNER-CHECKLIST.md). Every push to `main` is then built within the hour, independent of CRAN.

## Other clients

The same contract, generated for other platforms. The contract itself is described in the
[headless guides](https://github.com/se7enxweb/exponential/tree/main/doc/eng-us/headless) and on
[eZpedia](https://ezpedia.exponential.earth/en/exp/headless).

- Go: [github.com/se7enxweb/exponentialcms-client-go](https://pkg.go.dev/github.com/se7enxweb/exponentialcms-client-go)
- TypeScript: [@exponentialcms/client-typescript](https://www.npmjs.com/package/@exponentialcms/client-typescript) on npm
- Python: [exponentialcms-client](https://pypi.org/project/exponentialcms-client/) on PyPI
- Rust: [exponentialcms-client](https://crates.io/crates/exponentialcms-client) on crates.io
- Ruby: [exponentialcms-client](https://rubygems.org/gems/exponentialcms-client) on RubyGems
- Elixir and Erlang: [exponentialcms-client-elixir](https://github.com/se7enxweb/exponentialcms-client-elixir)
- Lua: [exponentialcms-client-lua](https://github.com/se7enxweb/exponentialcms-client-lua/releases), GitHub releases
- Dart and Flutter: [exponentialcms_client](https://pub.dev/packages/exponentialcms_client) on pub.dev
- PHP: [se7enxweb/exponentialcms-client-php](https://packagist.org/packages/se7enxweb/exponentialcms-client-php) on Packagist
- Swift and Objective-C: [exponentialcms-client-swift](https://swiftpackageindex.com/se7enxweb/exponentialcms-client-swift) for Swift Package Manager
- C++/Qt (KDE): [exponentialcms-client-qt](https://github.com/se7enxweb/exponentialcms-client-qt)
- Vala/GObject (GNOME): [exponentialcms-client-vala](https://github.com/se7enxweb/exponentialcms-client-vala)
- Haiku: [exponentialcms-client-haiku](https://github.com/se7enxweb/exponentialcms-client-haiku), native C++ on the Network Kit
- Amiga: [exponentialcms-client-amiga](https://github.com/se7enxweb/exponentialcms-client-amiga), AmigaOS 3.x, 4.x and MorphOS
- A Flutter reader app built on the Dart client: [exponentialcms-example-flutter](https://github.com/se7enxweb/exponentialcms-example-flutter)

## Versions

The first version is 0.0.1 (`Version` in DESCRIPTION). A version is a tag `v<version>` on `main`; a published
version is never changed or replaced. `NEWS.md` (for R) and `CHANGELOG.md` say the same.

## Licensing

MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later, at your choice. See [LICENSING.md](LICENSING.md).
