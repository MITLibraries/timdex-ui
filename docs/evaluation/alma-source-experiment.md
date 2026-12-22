# Where should All-tab search get Alma records?

**Proposed experiment · No change to live search**

Compare source placement before adding more merge settings. Moving Alma changes which records compete for each backend’s top positions. It also changes what it means to favor Primo. Keep zipper fixed for the first comparison, then replay existing weighting options offline.

## Why test this now?

In the [30-search study](../../../timdex-analysis/analysis/search_evaluation/five-scorers-30-searches.md), 221 of 532 Primo candidates had Alma IDs and 311 had CDI IDs. Nine carried an Alma FRBR group ID. Of 18 eligible known-item searches, 15 had an accepted Primo Alma record. Eight had accepted records only from Alma in the captured pools.

We replayed the ten topical searches and counted the first ten merged positions per query. These counts describe returned records. We have no evidence of views or clicks.

| Merge | Alma via Primo | CDI via Primo | Other TIMDEX |
| --- | ---: | ---: | ---: |
| Zipper | 28 | 20 | 52 |
| Four Primo, one TIMDEX | 43 | 31 | 26 |

The extra Primo positions included 15 more Alma records and 11 more CDI records. The [weighted merge results](../../../timdex-analysis/analysis/search_evaluation/merge-ceilings.md) cannot tell us which collection earned the gain. A 4-to-1 Primo preference would become a 4-to-1 CDI preference after the move.

## Two questions, six captures per query

| Question | Current route | Proposed route |
| --- | --- | --- |
| Which engine retrieves and ranks catalog material better? | Primo Alma only, scope `catalog_use` | TIMDEX Alma only, `sourceFilter: ["MIT Alma"]` |
| What would users receive on the All tab? | Primo `all_use` (Alma + CDI) merged with TIMDEX local collections excluding Alma | Primo `cdi_use` merged with TIMDEX local collections including Alma |

The isolated comparison needs two lists. The All-tab comparison needs four more. Fetch each directly. Removing Alma from a truncated Primo list cannot recover CDI records that would have filled those slots. Combining two independent TIMDEX lists would skip competition between Alma and other local records inside TIMDEX.

### Preflight

- Verify the current TIMDEX alias and an Alma-inclusive index or alias. Compare source inventories, freshness, mappings and scoring. The only intended collection difference is MIT Alma. Document any other differences.
- Verify actual returned IDs and sources with positive controls for a known Alma item, a CDI article and a repository item. Confirm the mixed TIMDEX scope can retrieve both Alma and other local material. Check that the CDI scope excludes Alma records.
- In timdex-ui, `PrimoSearch` maps the `alma`, `cdi` and `all` tabs to the three Primo scopes. `SearchController#prepare_timdex_query` applies the Alma filter to `timdex_alma`. `TIMDEX_INDEX` selects the index. `TIMDEX_SOURCES` populates the advanced-search picker. The existing All-tab collector needs a development-only extension for these distinct captures.
- Isolate caches by route, index, query, filters, mode and depth. Pace requests below the local throttle. Checkpoint each response, retry failures separately and preserve successful empty lists.

### First run

1. Start with the eight Alma-dependent cases (a10, a14, a16, a23, a34, a39, a53, a66) plus the three controls. Verify identity mapping before replaying all 30 cases. Treat these as development data.
2. Collect both routes in the same time window, alternating request order. Use 20 candidates per backend and hold text, Boolean logic, filters, full text and global scoring constant. Start with TIMDEX keyword mode. Preserve native order, scores, timestamps, hit counts and errors.
3. Repeat the three TIMDEX requests in hybrid mode against the same frozen Primo lists. Compare routes within each mode. See the [paired mode study](../../../timdex-analysis/analysis/search_evaluation/keyword-vs-hybrid.md).
4. Before making a recommendation, run fresh held-out searches covering exact editions, ISBNs, serials, multiple formats, CDI articles, theses, archives, guides and mixed topics. Include cases that succeed in only one source. Keep a separate sample of ordinary All-tab traffic.

## Compare equivalent records fairly

Preserve API and record ID alongside collection, Alma MMS ID where available, group ID, edition, format, year, identifiers and full-record destination. Extend the current export where needed. Keep real queries and captures local and ignored by Git.

Validate sample Primo Alma IDs against TIMDEX records before relying on prefix conversion. One Primo group may represent multiple editions. Keep group IDs separate from MMS IDs, verify member records where possible and flag uncertain matches. A CDI record can describe the same work as an Alma record even when both scopes are correct.

Define whether a known item requires an exact edition or any acceptable version before grading. Record equivalent targets in both APIs. Report items reachable only through group expansion separately. Reuse judgments only when identity and relevance match. Shuffle new candidates and hide source ranks, scores and route during grading. Track repeated works in the top ten and run a sensitivity check giving credit only to the first acceptable copy of a work.

## Evaluate in order

1. **Alma alone.** Measure target recovery at 20, Hit@5 and reciprocal rank for catalog cases. Investigate misses by identifier to separate absent records, grouping and ranking below the cutoff. For topical cases use a shared ideal ranking from the union of both Alma lists.
2. **All tab with zipper.** Compare paired nDCG@10, nDCG@5 and @20, Hit@5 and MRR. Use a shared ideal from the All-tab candidates across both routes. Use the same verified target set and denominator for both routes. Count a verified one-sided miss as zero on that side in both experiments. The current runner excludes retrieval misses, so adjust the paired analysis before relying on its averages. Report unverified targets and misses on both sides separately.
3. **Explain regressions.** Locate the first stage where the record disappeared or fell in rank. Check whether other local collections or CDI lost relevant positions. Inspect grouping, duplicate works, full-record links and paths to access. Track latency and failures separately.
4. **Recalculate the ceilings.** For each route compute the [best order-preserving merge](../../../timdex-analysis/analysis/search_evaluation/merge-ceilings.md) against the shared ideal. Replay the five existing Primo-to-TIMDEX ratios (4 to 1, 2 to 1, 1 to 1, 1 to 2, 1 to 4). Compare the best fixed ratio with the hindsight per-query maximum. Freeze selected weights before held-out evaluation.

## Decision

If TIMDEX retrieves the catalog targets but zipper buries them, test weighting. If records disappear inside the mixed TIMDEX list, investigate coverage and retrieval settings first. A merge cannot recover a missing candidate. If relevance improves but grouping or access breaks, resolve those failures before deployment.

Choose the source split using held-out relevance and access checks for Alma, CDI and other local materials. Then assess how much additional benefit Jev could offer for mode selection or weighting. Confirm promising changes with human review in Quepid.
