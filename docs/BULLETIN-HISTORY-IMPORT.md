# One-time bulletin history import and persistence repair

## Cache repair

Official refresh already wrote an atomic network cache. On relaunch, a successful GitHub/R2 refresh replaced the saved `uscisCharts` dictionary, including months missing from the response. The approved upstream supplied only September–November 2026, so a locally verified December rule disappeared.

Both official and network commits now merge against the latest in-memory snapshot, per month and visa family. An omitted field retains its last known value; explicit new values replace it. The merged snapshot is written before publishing the UI state. Newly discovered months and publication metadata are retained as well. Tests cover cache encode/decode followed by another sparse refresh, partial family-only updates, concurrent-request ordering semantics, and historical exceptions.

## Historical data and date semantics

`enrich-bulletin-history.py` follows the month links observed on USCIS's public historical index, verifies each page's month/title, and reads the selected chart captions/tables. Legacy ambiguous labels are checked against the normalized official cutoff cells. Category/country references such as “Use Final Action Dates Chart above” take precedence; mixed months are not flattened into a single universal rule.

The optional public field `uscisChartExceptions[month][kind][category][country]` overrides the monthly default. Native and mock Priority calculations use the effective rule. This matters, for example, for ROW EB-3 vs China EB-3 in January 2020. Current 2026 selections have no category/country exceptions in the collected official pages.

The downloadable metadata distinguishes:

| Field | Meaning |
| --- | --- |
| `officialPublishedOn` | Explicit official evidence of original DOS publication; null if unverified |
| `officialDocumentDate` | CA/VO date printed on the DOS document, not its first public release |
| `bulletinAnnouncement.date` | AILA's dated availability announcement, not a guaranteed first release |
| `uscis.publishedOn` | Publication date declared by the USCIS monthly filing-chart page |
| `uscis.charts` / `tableBOpen` | Monthly defaults for family and employment |
| `uscis.categoryOverrides` | Exact category/country exceptions to those defaults |

Every collected chart record includes its official source URL and SHA-256. Announcements include their AILA URL/hash. Cutoffs retain the approved GitHub source. Unknown dates remain null, never substituted with download dates, PDF creation dates or Git commit timestamps. Annual summaries describe monthly defaults and identify months with exceptions.

## Reproduce or publish

```sh
python3 scripts/fetch-upstream-bulletins.py
python3 scripts/enrich-bulletin-history.py
python3 scripts/check-bulletin-history.py
python3 scripts/publish-bulletins.py --source .build/exports/visa-bulletins-complete.json --publish
```

The exporter writes immutable monthly shards, the historical metadata JSON and a single downloadable combined snapshot. The publisher verifies every public object's size/hash before committing the manifest last. Only public bulletin facts are uploaded; no case, profile, account or session data enters this pipeline. This is a one-time import; no scheduled service is installed.

## Validation

Domain/sync regressions, offline historical-parser/export checks, mock checks, and a successful Xcode device build at 8:50 PM Pacific on December 3, 2026 validate the source changes. Live R2 checks and final collection counts are recorded below after publication. A full physical-device force-quit/relaunch UI test is distinct from the executable cache round-trip tests.

## Collected coverage

{
  "months": 135,
  "uscisChartMonths": 135,
  "officialPublicationDates": 1,
  "officialDocumentDates": 131,
  "datedAnnouncements": 126
}

All 135 USCIS monthly pages declare a publication date in their article metadata. DOS exact first-release dates remain unverified except October 2015 (September 9, 2015, explicitly stated by USCIS/DOS). Missing announcement dates remain null.

For 2026, employment-based Table B is selected in January–April and October–December; May–September use Table A. Family defaults select Table B in all twelve months. Source links and hashes are in the downloadable metadata.

## Published R2 release

Release: `e5dae59389525e1ad41fbd85c507bfd6698ac989ff1f00e10cedcf2b3974b6d7`. All 137 immutable data objects were uploaded and verified through the public R2 URL before the manifest was committed. Publisher completed successfully.

- Manifest: https://pub-5d9874c5e6e04631bca5e28e46013887.r2.dev/v1/manifest.json
- Combined JSON: https://pub-5d9874c5e6e04631bca5e28e46013887.r2.dev/v1/releases/e5dae59389525e1ad41fbd85c507bfd6698ac989ff1f00e10cedcf2b3974b6d7/snapshot.json
- Metadata JSON: https://pub-5d9874c5e6e04631bca5e28e46013887.r2.dev/v1/releases/e5dae59389525e1ad41fbd85c507bfd6698ac989ff1f00e10cedcf2b3974b6d7/history-metadata.json

## Final verification evidence

- Publisher verified all 137 public data objects, then uploaded and publicly verified the manifest. A separate live GET matched the saved published manifest byte-for-byte.
- The native repository accepted that independently downloaded live manifest, validated all monthly hashes against the real cached dataset, decoded all 135 official filing rules and country/category exceptions, and retained December 2026 China EB-3 Table B after cache serialization plus a sparse refresh.
- Direct CLI URLSession networking failed with DNS error -1003 in the task environment (including the GitHub fallback). The successful native adapter checks therefore used `--downloaded-r2-manifest`, not a simulated claim of native HTTP success. Public HTTP delivery was separately verified by the publisher and curl. Physical-device force-quit/relaunch UI behavior still needs a device run.
- Offline domain/network/cache checks, historical-source/export checks, 55 mock checks and `git diff --check` passed. The native iOS build passed in Xcode at 8:50 PM Pacific.

## Native metadata consumption and Priority follow-up

The native R2 reader now validates and decodes the manifest's historical metadata object, including `uscis.publishedOn` and its source URL. The verified metadata revision is persisted with the shared public snapshot; unchanged revisions reuse that cache. Metadata validation failure rejects the transaction rather than publishing partial data. A sparse fallback cannot remove known dates.

Priority Date, Visa Bulletin and History all use the same AppStore snapshot and repository. R2 is preferred; GitHub is a network fallback and explicit Refresh Dates reads official public pages. Successful fetch time is persisted, so automatic loads within five minutes of the last check make no request after relaunch either. Later checks reuse unchanged monthly shards/metadata by hash. Manual refresh bypasses the throttle. Old caches missing metadata upgrade immediately once.

The accepted display is **USCIS Published**, using the monthly filing-chart announcement's declared publication date. December 2026's official page declares **November 27, 2026**; on December 3 this is **6 days ago**. This identifies the USCIS source and does not represent the unverified DOS first public release. Explicit official refresh follows observed monthly USCIS links, verifies the page month, reads publication metadata and retains the source URL.

Priority profile and bulletin cards now share the requested typography/alignment. The latest card includes Table A/B cutoffs and a Table B tag; Current is hidden when its month matches Latest and otherwise omits elapsed days. Native and local mock are updated together; the hosted preview was not republished.

Validation: Xcode built the revised native application successfully at 9:40 PM Pacific on December 3 (iOS 27.2 device SDK). Domain/freshness checks, metadata download/reuse/corruption checks, downloaded-live-R2 decoding, and 57 mock checks passed. Xcode UI automation repeatedly timed out while selecting the isolated inspection scheme, so this follow-up has no completed simulator visual inspection. The temporary inspection launch override was restored. Device force-quit/relaunch behavior remains covered by executable cache round-trip tests, not a claimed physical-device run.

### History publication-field repair

History's Monthly Record subtitle still read the legacy DOS `publicationDates` dictionary after Priority had switched to USCIS metadata. This produced Not provided despite dates already existing in the shared cache. Native History now reads `uscisPublishedOn(month)` and labels it USCIS Published; the mock uses the same source selection for Priority and History. It never substitutes DOS document dates. A fresh public R2 manifest/metadata download matched its declared SHA-256 and contained USCIS dates for all 135 months (December 2026: November 27, 2026). No R2 re-upload or extra per-record HTTP requests are needed.

Validation: 58 mock checks passed, including History's source selection and missing-date handling. The native adapter test verifies that all 135 published R2 months expose a parseable date through History's accessor. `git diff --check` passed. This repair's CLI iOS build was blocked by sandbox permission errors launching Swift's macro plugins (`sandbox_apply: Operation not permitted`, followed by State/Observable macro response errors) and unavailable CoreSimulator services; it is not a successful app build or simulator inspection.
