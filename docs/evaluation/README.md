# Capture All-tab candidates for reranker

From the timdex-ui root, with development configured for the intended Primo
and TIMDEX endpoints, run

```sh
bin/rails evaluation:collect INPUT=docs/evaluation/queries.json OUTPUT=tmp/evaluation/sample DEPTH=20
```

This makes live read-only searches. The queries are hand-picked examples.
For other runs, use a reviewed local JSON array with unique string IDs, queries,
intent, and kind (`known` or `topical`). Optional fields are `query_mode`
(default `keyword`) and verified `targets` for known items, such as
`["primo:123"]`. Keep actual search samples and all output under ignored
`tmp/evaluation/`. Use a new output directory each time.

The development-only task makes a fresh in-process HTML request to
`/results` for each case with All-tab load-more enabled, default AND, and
no user cookies or filters. Each request has its own in-memory cache.
Asking for one visible result triggers a single chunk from each API.
The collector reads the two ordered, deduplicated source arrays from the
merged state written by MergedSearchService. It exports selected metadata
and the scores passed to reranker. Missing backend scores may already have
been converted to zero by the UI. Check both creators and contributors for
author information.

Depth defaults to `ALL_TAB_RESULTS_PER_SOURCE` (fallback 50). Counts can be
lower due to source exhaustion or deduplication. The task checkpoints
`snapshot.json` after each query. A failed case carries an error and the
task exits unsuccessfully after processing the batch. Successful empty lists
are valid. A new capture gets its own version.

From a sibling reranker checkout, replay the saved inputs offline with

```sh
bundle exec rake evaluate EVAL_DATA=../timdex-ui/tmp/evaluation/sample DEPTH=20
```

Use the same depth or a smaller prefix. The report includes diagnostics
immediately. For relevance scoring, verify known-item targets and prepare a
matching `judgments.json` for topical cases as described in reranker's
`evaluation/README.md`. Never reuse grades across snapshots without review.

From the TIMDEX UI checkout, run the focused Rails tests for scorer
configuration, fallback, and response logging:

```sh
bin/rails test test/models/merged_search_service_test.rb test/controllers/search_results_logging_test.rb
```

The Reranker checkout's `evaluation/README.md` shows how to run the gem's
test suite and replay every scorer against the same candidate data.
