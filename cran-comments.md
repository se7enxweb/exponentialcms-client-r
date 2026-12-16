## Test environments

* GitHub Actions (r-lib/actions), ubuntu-latest: R release, R devel, R oldrel-1
* GitHub Actions, macos-latest: R release
* GitHub Actions, windows-latest: R release

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission.

## Notes

* The package is a client of a web API. The examples that need an installation of the API are in `\dontrun{}`;
  the tests answer every request with recorded or mocked responses (httptest2 and httr2's
  `with_mocked_responses()`) and make no network requests.
* The package is available under one of three licenses at the user's choice
  (`MIT + file LICENSE | LGPL (>= 2.1) | GPL (>= 2)`).
