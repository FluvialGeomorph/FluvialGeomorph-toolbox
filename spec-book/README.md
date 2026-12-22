# Specification book

These presentation files are repository-owned. Edit the introductions and
`book.json` reading parts, path overrides, role labels, and exclusions as needed;
requirements and authority remain in AGENTS and dev. Setup preserves existing files.

```r
reproducibleai::build_spec_book(".", output = "dev-spec")
reproducibleai::check_spec_book(".", output = "dev-spec", strict = TRUE)
```

The default output is the managed subtree `dev-spec/`. This is developer-only output; no package-site or manual-book navigation is added.
These commands build local files; they do not publish or install dependencies.

Rendering needs Quarto plus the optional R packages openssl, xml2, and yaml.
Set `REPRODUCIBLEAI_QUARTO` or the `quarto` argument when Quarto is not on PATH.
Source documents and developer code are not executed. Referenced local code/assets
are included as snapshots. External links are not fetched or validated.

Each repository/book builds and checks independently; sibling checkouts and books
are never required. Outside-repository links become explicit unbundled/unassessed
reference records without traversing those paths. Optional declared destinations can use `external_references` in book.json. Keys
are `source/path.md::original-link-target`; values contain a `note` and optionally a verified HTTP(S) `url`. These become visibly external
reference records, not implicit filesystem imports or accepted authorities.

Freshness checks compare inventory, inputs, reference snapshots, renderer
version, and output bytes. Fresh does not mean scientifically correct, complete,
accepted, or implemented. Rebuild after relevant changes and inspect failures;
never refresh baselines merely to hide drift.

Presentation version 3 adds grouped native website navigation for the HTML
specification product. Curate `navigation.path_groups` in book.json using
`project`, `framework`, `mixed` or `other`; an unlisted path remains `other`.
These are reading purposes, not origin or acceptance declarations. The two part
arrays partition the configured engineering parts. Source pages stay expanded.
Whole framework documents and validated framework regions are visibly framed;
local changes, unknown origin and mixed documents remain explicit. Website mode
provides the nested navigation and previous/next links without custom JavaScript.
All source remains project-owned; labels do not establish acceptance or authorize
replacement. Existing presentation assets require reviewed adoption.

## FluvialGeomorph placement and maintenance

This is a developer-only book at ignored `dev-spec/`, outside any public `docs/` tree. It is not an analyst manual chapter, appendix or resource and is not deployed with the application.

The local policy route is `dev/architecture/fg-project-role.md`; shared requirements are in FG-architecture's project-context-participation feature. Use reproducibleai 2026.12.11.9000 or a compatible later version. Setup preserves existing project assets; builds stage with owner-code execution disabled. Review content and native freshness checks before any separately authorized publication.

Curate `navigation.path_groups` when adding a document. Groups describe reading purpose, not origin or acceptance. Explicit exclusions account for non-narrative binary/data assets; they do not delete evidence or remove the maintained findings. Standard native provenance/freshness checks remain enabled.
