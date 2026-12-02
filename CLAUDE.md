# USAID_cuts — working conventions

Replication (and later extension) of Rohner, Sunde, Vanden Eynde, Wright & Zeng (2026),
"Aiding peace or conflict? The impact of USAID cuts on violence", *Science* 392, eaed6802.
The organisation follows the owner's `lawyer_bureau` repo (read it for reference only,
never edit it): Gentzkow & Shapiro (2014), TIER, AEA Data Editor standards.

## Hard rules

- **No git operations.** Never commit, branch, merge, push, stash, reset, tag, or run `gh`.
  Only create and edit files. The owner reviews and commits.
- **Data never lives in the repo.** Raw and created data stay in Dropbox
  (`$dropbox` = `.../Carballidoportesm Dropbox/M Carballido Portes/USAID`). Raw folders
  (`ACLED_data`, `GODAD_data`, `GADM_v3.6_data`, `POLITY_V_data`, `SIMPLEMAPS_data`,
  `WORLDPOP_data`, `ERA5_data`, `GDELT_data`) are read-only inputs.
- **Independent replication.** Build everything from the Supplementary Materials
  (`00_Context_and_documents/science.aed6802_sm.pdf`) and raw data. Do not open the
  authors' Dataverse package (code or data) unless the owner says so.
- **Languages.** R only for spatial work (rasters, NetCDF, polygons, point-in-polygon).
  Everything else is Stata (StataNow 19 MP). R scripts hand off plain CSV files; Stata never
  reads R objects.

## Layout

```
USAID_cuts/
├── CLAUDE.md                    this file
├── README.md                    project overview and how to run
├── 00_Context_and_documents/    paper, SM, data_sources.txt, open_decisions.txt
│   └── decisions/               NNNN-title.md records once a choice is settled
├── 10_replication/
│   ├── code/                    master.do, _config.do, _config.R, _progs.do, numbered stages
│   ├── results/
│   │   ├── tables/              .tex produced by code, never hand-edited
│   │   ├── figures/             .pdf/.png produced by code
│   │   └── checks/              comparisons of our numbers against published ones
│   └── README.md
├── 20_extensions/               research beyond the replication (later)
└── 90_scratchpad/               throwaway exploration, not part of the pipeline
```

Dropbox side: `$dropbox/created/spatial` (R outputs), `$dropbox/created/build` (Stata
intermediates), `$dropbox/crosswalks` (hand-curated mappings, versioned by date in the name).

## Code conventions

- **Ordinal prefixes encode run order.** `1xx` build (R spatial `100–150`, Stata build
  `160–190`), `2xx` validation checks and descriptives, `3xx` analysis. Gaps leave room.
- **One entry point.** `master.do` runs everything downstream of raw data, including the R
  scripts via `shell "$rscript" <script>`. No manual steps.
- **Setup helpers start with `_`** (`_config.do`, `_config.R`, `_progs.do`). Every numbered
  script loads its config, so any script can run alone.
- **Paths:** machine-specific paths appear only in the per-user block of `_config.*`, keyed on
  `c(username)` / `Sys.info()["user"]`. Everywhere else use globals (`$raw_acled`, `$build`, …).
- **Parameters are pinned once** in `_config.do` (window, post date, exposure years,
  population product, thresholds) with a comment citing the SM page that fixes them, or the
  open-decision ID if it is our choice.
- **Every script header** states: purpose, `In:` files, `Out:` files, the SM table/figure it
  serves, and the open-decision IDs it implements.
- **Every built dataset is checked** (unique keys, expected N, no missing treatment) with
  `assert`/`isid` or `stopifnot` before saving.
- **Every published number we try to hit is compared in code**, written to
  `results/checks/<script>_vs_published.csv` (our value, published value, difference).
- **Ambiguities**: never decide silently. Log them in
  `00_Context_and_documents/open_decisions.txt` (ID `Dnn`), implement switchable options
  where feasible, and record the settled choice as a decision record.
