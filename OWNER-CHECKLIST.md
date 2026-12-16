# Owner checklist: CRAN and r-universe for exponentialcms

The release workflow (`.github/workflows/release.yml`) turns every tag `v<version>` into a GitHub release with the
source package `exponentialcms_<version>.tar.gz` (built with `R CMD build` and checked with
`R CMD check --as-cran`) and `SHA256SUMS`. CRAN has no upload API and no trusted publishing: a submission is made
by hand through the web form and confirmed by the maintainer by email. The package name `exponentialcms` was free
on CRAN on 2026-12-16.

**State (2026-12-16): waiting for the owner.** 0.0.1 is a GitHub release; it is neither on CRAN nor on r-universe.

## CRAN

The maintainer is the person in `Authors@R` of DESCRIPTION with the role `cre`: today `7x <info@se7enx.com>`. CRAN
sends the confirmation link to that address, and every later message (check problems on CRAN's machines, requests
to fix the package by a deadline) goes there too, so it must be read. CRAN's policy asks for a named person as
maintainer; when a person's name is to be used, change `Authors@R` in a new version (0.0.2) before submitting,
never in the released tarball.

1. Download the source package of the release, and its checksum:
   <https://github.com/se7enxweb/exponentialcms-client-r/releases/tag/v0.0.1>, `exponentialcms_0.0.1.tar.gz`
   (compare with `SHA256SUMS`: `sha256sum -c SHA256SUMS`).
2. Optional, recommended once: check it on CRAN's own Windows machines, <https://win-builder.r-project.org/upload.aspx>
   (R-devel), upload the tarball; the result comes to the maintainer address within about 30 minutes.
3. Open <https://cran.r-project.org/submit.html>:
   - Your name: the maintainer's name as in DESCRIPTION (`7x`); Your email: `info@se7enx.com`.
   - Package: upload `exponentialcms_0.0.1.tar.gz`.
   - Optional comment: paste the content of `cran-comments.md` of the tag.
   - **Upload package**, check the details CRAN read from DESCRIPTION, then **Submit package**.
4. CRAN sends an email to `info@se7enx.com` with a confirmation link. Open it and confirm (tick that the policies
   were read, **Upload package to CRAN**). Without the confirmation the submission is dropped.
5. CRAN's automatic checks answer by email within hours; then a person reviews the new package (days to a few
   weeks). Answer every request by a new version: fix on `main`, raise `Version` (0.0.2), add the sections to
   `NEWS.md` and `CHANGELOG.md`, tag `v0.0.2`, and submit that release's tarball with the answer in the comment.
   A version CRAN has seen is never submitted again with other content.
6. Once accepted, the package shows at <https://cran.r-project.org/package=exponentialcms>. Then the `install`
   line of the client list becomes `install.packages("exponentialcms")` and the registry CRAN.

## r-universe

r-universe builds the package from GitHub (binaries for Windows, macOS, Linux and WebAssembly, and a documentation
site) independent of CRAN. It reads the registry repository of the owner account.

1. Install the r-universe GitHub app on the `se7enxweb` account: <https://github.com/apps/r-universe/installations/new>
   (only the registry repository needs access).
2. Create the public repository `se7enxweb/se7enxweb.r-universe.dev` with one file `packages.json`:

   ```json
   [
     {
       "package": "exponentialcms",
       "url": "https://github.com/se7enxweb/exponentialcms-client-r"
     }
   ]
   ```

3. Within an hour <https://se7enxweb.r-universe.dev> builds the package; every later push to `main` is rebuilt by
   itself. Installing: `install.packages("exponentialcms", repos = c("https://se7enxweb.r-universe.dev",
   "https://cloud.r-project.org"))`.

## Afterwards

- Add the registry link (CRAN or r-universe) to the client list once the package is there.
