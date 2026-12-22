[![Maintainability](https://api.codeclimate.com/v1/badges/d766c34cd3d13be411e2/maintainability)](https://codeclimate.com/github/MITLibraries/timdex-ui/maintainability)

# TIMDEX UI

A discovery interface backed by [the TIMDEX API](https://github.com/MITLibraries/timdex).

## Architecture decision records (ADRs)

This repository contains ADRs in the docs/architecture-decisions directory.

adr-tools should allow easy creation of additional records with a standardized template.

## TIMDEX UI Flow Diagram

Note: this is a logical flow diagram and not a direct representation of object relationships. It is also a guide, not
a set of rules to follow. If implementation is done differently, please update this diagram to reflect that intentional
change as part of the work.

```mermaid
  flowchart TD
    UserInput --> Enhancer
    UserInputAdvanced --> Enhancer

    Enhancer --> QueryBuilder

    QueryBuilder --> Timdex

    Timdex --> Results --> Analyzer
    Timdex --> Errors
    Errors --> UI

    Analyzer --> Records --> UI
    Analyzer --> Facets --> UI
    Analyzer --> Pagination --> UI
    Analyzer --> Info --> UI

    Enhancer --> Actions
    
    Actions --> Info

    Analyzer("Analyzer 🔎")
    Enhancer("Enhancer 🔎")
    Errors("Errors ‼️")
    Info("Info ℹ️")
    Pagination("Pagination 🔢")
    Records("Records 📚")
    UI("Results UI 🤩")
    UserInput("User Input 🤷🏽‍♀️")
    UserInputAdvanced("User Input Advanced 🦸‍♀️")
```

## Developer notes

### Confirming functionality after dependency updates

This application has test coverage >95%, so running the test suite is likely sufficient to confirm
functionality in most cases. Some click testing is also useful, particularly if there have been
updates to `graphql-ruby` or `graphql-client`:

1. Confirm that basic and advanced searches do not error and return results.
2. Confirm that geospatial searches (bounding box and distance) do not error and return results. (Note that this
requires testing against an index that contains geospatial records.)
3. Confirm that filters from multiple categories can be applied and removed, both on the sidebar
and the panel beneath the search form.

Check that the `:geodata` feature is working by ensuring that
UI elements specific to GDT (e.g., geospatial search fields or the 'Ask GIS' link) appear with the
feature flag enabled, and do not when it is disabled.

### Rack Attack

This application uses [Rack Attack](https://github.com/rack/rack-attack).

See `Optional Environment Variables` for more information.

### Search result logging

Search responses extend the existing structured request log with `event_type: search_results_response`
and `event_version: 1`. The payload includes the existing `searchterm`, `search_tab`, `query_mode`,
`ui_mode`, and backend hit totals, plus:

- `returned_results`: an ordered array of `{api, record_id, position}` entries for Primo and TIMDEX.
  IDs come from the normalized record's `identifier`; `api` distinguishes their namespaces.
  Positions are one-based ranks in the combined result list, including records without IDs.
  Grouped Primo Alma records also include an optional `frbr_group_id` on their entry;
  CDI dedup groups are excluded. This replaces the separate `frbr_group_ids` log field.
- `returned_results_count`: the number of entries with an ID in that array, distinct from total hits.
- `response_kind`: `append` for Turbo Stream responses, otherwise `initial` (including paginated HTML/JSON).
- `search_outcome`: `error` for backend errors or HTTP errors, otherwise `success`.
- `merge_algorithm`: the effective `ALL_TAB_SCORER` name
  in load-more mode, or `legacy_zipper` for legacy combined pagination. Invalid scorer values
  fall back to `zipper`. Null for source-specific and GeoData responses where no merge runs.

Turbo responses log only the appended records; HTML and JSON log the records included in that
response. HTML error/continuation views that suppress results log an empty array. Logging occurs
after result selection, so cache hits are included and fetched-but-unused merge candidates are excluded.
Missing IDs are omitted without changing the positions of subsequent records.

These events measure returned records, not viewport visibility, clicks, or fulfillment. Production
request logs also carry IP/User-Agent tags: downstream long-term exports must explicitly allowlist
analytics fields and exclude those operational identifiers. The Rails change adds no export calls
or separate per-record log lines.

### Required Environment Variables

- `ALMA_OPENURL`: The base URL for Alma openurls found in CDI records.
- `EXL_INST_ID`: The Ex Libris Institution ID. Used for constructing URLs.
- `MIT_ALMA_URL`: The base URL for MIT Libraries' Alma instance (used to generate SRU API lookups).
- `MIT_PRIMO_URL`: The base URL for MIT Libraries' Primo instance (used to generate record links).
- `PRIMO_API_KEY`: The Primo Search API key.
- `PRIMO_API_URL`: The Primo Search API base URL.
- `PRIMO_INST_ID`: Our Ex Libris Instituion ID
- `PRIMO_SCOPE`: The Primo Search API `scope` used in Primo UI links. Does not affect our API calls. Ask Enterprise Systems for value.
- `PRIMO_TAB`: The Primo Search API `tab` used in Primo UI links. Does not affect our API calls. Ask Enterprise Systems for value.
- `PRIMO_VID`: The Primo Search API `vid` (or 'view ID`) param. Used in both our API calls and Primo UI. Ask Enterprise Systems for value.
- `SECRET_KEY_BASE`: You can generate this via `bin/rails secret`. Please do not re-use the production value locally.
- `SYNDETICS_PRIMO_URL`: The Syndetics API URL for Primo. This is used to construct thumbnail URLs.
- `TIMDEX_GRAPHQL`: Set this to the URL of the GraphQL endpoint. There is no default value in the application.

### Optional Environment Variables

- `ABOUT_APP`: If populated, an 'about' partial containing the contents of this variable will render on 
`basic_search#index`.
- `ACTIVE_FILTERS`: If populated, this list of strings defines which filters are shown to the user, and the order in which they appear. Values are case sensitive, and must match the corresponding aggregations used in the TIMDEX GraphQL query. Extraneous values will be ignored. If not populated, all filters will be shown.
- `BOOLEAN_OPTIONS`: comma separated list of values to present to testers on instances where `BOOLEAN_PICKER` feature is enabled.
- `DEFAULT_QUERY_MODE`: Default query mode for TIMDEX searches. Accepts `keyword` (lexical search), `semantic` (vector-based), or `hybrid` (combined approach). Defaults to `keyword` if unset. Can be overridden per-request via the `queryMode` URL parameter.
- `FEATURE_BOOLEAN_PICKER`: feature to allow users to select their preferred boolean type. If set to `true`, feature is enabled. This feature is only intended for internal team
  testing and should never be enabled in production (mostly because the UI is a mess more than it would cause harm).
- `FEATURE_BOT_DETECTION`: When set to `true`, enables bot detection using crawler_detect and Cloudflare Turnstile challenges for suspected bots on search result pages. Requires `TURNSTILE_SITEKEY` and `TURNSTILE_SECRET` to be set. If disabled, bots may crawl search results freely.
- `FEATURE_GEODATA`: Enables features related to geospatial data discovery. Setting this variable to `true` will trigger geodata
mode. Note that this is currently intended _only_ for the geodata app and
may have unexpected consequences if applied to other TIMDEX UI apps.
- `FEATURE_SEARCH_TUNING` enables optional URL overrides for TIMDEX keyword and hybrid searches (off by default).
  Requires an API supporting the five lexical tuning arguments. Use `multi_match_type=best_fields` or
  `multi_match_type=cross_fields` and set any of `expanded_title_boosts`, `title_phrase_contributor_boost`,
  `partial_title_phrase_boost` and `title_author_boost` to `true` or `false`. Invalid or omitted values use API defaults.
  For example, `/results?q=dune+herbert&tab=timdex&multi_match_type=cross_fields&title_author_boost=true`.
- `FEATURE_GLOBAL_SCORING`: Pass `useGlobalScoring: true` to all TIMDEX GraphQL search queries; defaults to false
- `FEATURE_OA_ALWAYS`: Enables OpenAccess links from OpenAlex whenever they are available, not just when LibKey does not return data. `OPENALEX_EMAIL` must also be set.
- `FEATURE_PAGINATION_LOAD_MORE`: Enables load-more pagination mode across results pages. When disabled, the app uses traditional previous/next pagination.
- `FEATURE_RECORD_LINK`: Display the 'View full record' link below each record.
- `FEATURE_SIMULATE_SEARCH_LATENCY`: DO NOT SET IN PRODUCTION. Set to ensure a minimum of a one second delay in returning search results. Useful to see spinners/loaders. Only introduces delay for results that take less than one second to complete.
- `FEATURE_TAB_PRIMO_ALL`: Display a tab for displaying the combined Primo data (CDI + Alma)
- `FEATURE_TAB_TIMDEX_ALL`: Display a tab for displaying the combined TIMDEX data. `TIMDEX_INDEX` affects which data appears in this tab.
- `FEATURE_ALL_TAB_ALMA_VIA_TIMDEX`: Set to `true` in your local environment to use Primo CDI and the TIMDEX `all-current` alias for All-tab searches. The flag defaults to off.
- `FEATURE_TAB_TIMDEX_ALMA`: Display a tab for displaying Alma data from TIMDEX. `TIMDEX_INDEX` must include `Alma` data or no results will return.
- `FEATURE_TIMDEX_FULLTEXT`: Activate fulltext searching for sources in TIMDEX that support it
- `FEATURE_PRIMO_NDE_LINKS`: Enables all Primo UI links to target the NDE version of Primo. When enabled, links will use `/nde/search` and `/nde/fulldisplay` paths along with the NDE view ID from `PRIMO_NDE_VID`.
- `FILTER_ACCESS_TO_FILES`: The name to use instead of "Access to files" for that filter / aggregation.
- `FILTER_CONTENT_TYPE`: The name to use instead of "Content type" for that filter / aggregation.
- `FILTER_CONTRIBUTOR`: The name to use instead of "Contributor" for that filter / aggregation.
- `FILTER_FORMAT`: The name to use instead of "Format" for that filter / aggregation.
- `FILTER_LANGUAGE`: The name to use instead of "Language" for that filter / aggregation.
- `FILTER_LITERARY_FORM`: The name to use instead of "Literary form" for that filter / aggregation.
- `FILTER_PLACE`: The name to use instead of "Place" for that filter / aggregation.
- `FILTER_SOURCE`: The name to use instead of "Source" for that filter / aggregation.
- `FILTER_SUBJECT`: The name to use instead of "Subject" for that filter / aggregation.
- `FORMAT_TOKEN`: If defined, user agents can request results in JSON format by providing this value in the `format_token` querystring parameter.
- `GLOBAL_ALERT`: The main functionality for this comes from our theme gem, but when set the value will be rendered as
  safe html above the main header of the site.
- `THIRDIRON_KEY`: An access key assigned by Third Iron to enable this application to interact with the Libkey service.
- `THIRDIRON_ID`: An institutional ID value assigned by Third Iron to interact with the Libkey service.
- `MATOMO_CONTAINER_URL`: This is one of two options for integrating a TIMDEX UI application with Matomo - the Tag Manager. This is the only parameter needed for using a tag manager container.
- `MATOMO_SITE_ID`: Integrating with Matomo using the legacy approach (instead of Tag Manager) requires two values: the site id and a URL. This is one of those legacy values.
- `MATOMO_URL`: Integrating with Matomo using the legacy approach (instead of Tag Manager) requires two values: the site id and a URL. This is one of those legacy values.
- `OPENALEX_EMAIL`: required to enable OpenAlex OpenAccess lookups. In dev use your personal email. In production we'll use a Moira.
- `ORIGINS`: sets origins for CORS (currently used only for TACOS API calls).
- `PLATFORM_NAME`: The value set is added to the header after the MIT Libraries logo. The logic and CSS for this comes from our theme gem.
- `PRIMO_NDE_VID`: The Primo view ID for NDE Only required if `FEATURE_PRIMO_NDE_LINKS` is enabled. Ask Enterprise Systems for value.
- `PRIMO_SKIP_DELIVERY`: default is `true`. Determines if `skipDelivery=true` or `skipDelivery=false` is added to Primo API calls. This affects performance and possibly responses.
- `PRIMO_TIMEOUT`: The number of seconds before a Primo request times out (default 6).
- `REQUESTS_PER_PERIOD` - number of requests that can be made for general throttles per `REQUEST_PERIOD`
- `REQUEST_PERIOD` - time in minutes used along with `REQUESTS_PER_PERIOD`
- `RESULTS_GLOBAL_LIMIT_PER_SEC` - maximum requests per second to `/results` and `/record` endpoints across all **non-safelisted** IPs (default 30). This protects against distributed botnet volume attacks by limiting total throughput regardless of source IP. When exceeded, requests are redirected to Turnstile. Must be used alongside per-IP throttling.
- `RESULTS_THROTTLE_LIMIT` - number of requests to `/results` and `/record` endpoints per `RESULTS_THROTTLE_PERIOD` (default 10). This is much stricter than the general throttle to defend against distributed botnet attacks. When this limit is exceeded, requests are redirected to Turnstile for challenge verification rather than returning a hard 429 error, allowing legitimate users to prove they're human.
- `RESULTS_THROTTLE_PERIOD` - time in minutes for `/results` and `/record` endpoint throttle (default 1 minute). Throttled requests are redirected to Turnstile for verification.
- `TURNSTILE_GRACE_PERIOD` - time in minutes that an IP is whitelisted from throttling after successfully passing Turnstile verification (default 15 minutes). This prevents users from being re-challenged repeatedly.
- `RACK_ATTACK_VERBOSE_LOGGING` - Set to `false` to disable detailed Rack::Attack throttle event logging to stdout (default `true`). Useful for reducing test output noise while still maintaining throttle functionality.
- `RACK_ATTACK_REDIS_URL` - Optional. If set, uses a dedicated Redis cache store for Rack Attack throttle counters, isolating throttle traffic from application cache. On Heroku, provision with: `heroku addons:create heroku-redis:mini --as RACK_ATTACK_REDIS` (Heroku automatically appends `_URL` to create this env var). If unset, falls back to `Rails.cache`.
- `BLOCKED_USER_AGENTS` - comma-separated list of user agent strings to hard-block with 403 Forbidden responses (bypasses throttling; much cheaper). Default blocks `Sogou web spider` which was responsible for 76.94k spoofed attack requests from non-Chinese IPs. Example: `"Sogou web spider,BadBot/2.0"`
- `REDIRECT_REQUESTS_PER_PERIOD`- number of requests that can be made that the query string starts with our legacy redirect parameter to throttle per `REQUEST_PERIOD`
- `REDIRECT_REQUEST_PERIOD`- time in minutes used along with `REDIRECT_REQUESTS_PER_PERIOD`
- `ALL_TAB_RESULTS_PER_SOURCE`: Number of candidate results to fetch from each API (Primo and TIMDEX) when the combined all tab needs to grow its cached reranked pool. Defaults to 50 if unset. This is not the number of results shown per click; use `RESULTS_PER_PAGE` for that. Keep below 960 to avoid hitting Primo's offset limit.
- `ALL_TAB_SCORER`: Scorer to use when merging results on the combined all tab. Valid values: `zipper` (default), `title_zipper`, `title_weighted`, `metadata_weighted`, `zscore`, `hybrid`, `gap`, `gap_demotion`, `simple`, and `random`. See the [reranker gem](https://github.com/MITLibraries/reranker) for details.
- `LOAD_MORE_MAX_RESULTS`: Maximum number of results shown through load-more on the all tab and source-specific tabs. Defaults to 200 if unset. Also bounds cumulative reconstruction after a full-page reload: requests beyond the cap reconstruct only the capped result set, and no further load-more link is shown. The final batch can be smaller than `RESULTS_PER_PAGE`. Does not limit traditional pagination, source-specific JSON pagination, or GeoData.
- `RESULTS_PER_PAGE`: The number of results shown in the initial batch and added by each "Load more results" click. For source-specific tabs this also remains the underlying API page size. Defaults to 20 if unset.
- `ROBOTS_ENV`: Determines which version of `robots.txt` is used. This is read by the Robots controller. Any value other than `production` results in the non-production version being used.
- `SCOUT_AUTO_INSTRUMENTS`: default is `false`. Recommended setting is `true` unless we add manual instrumentation in the future.
- `SCOUT_DEV_TRACE`: only set in dev. Enables local, in-browser traces (does not send to ScoutAPM service. Other SCOUT ENV should not be set when using this)
- `SCOUT_KEY`: retrieve from ScoutAPM app. Required to enable ScoutAPM.
- `SCOUT_MONITOR`: Set to true to enable monitoring. No other settings do anything without this (other than `SCOUT_DEV_TRACE`).
- `SCOUT_NAME`: Set to name of app and environment. Example for production Unified Search, `use-prod`.
- `SEMANTIC_LOGGER_MULTILINE`: development only config. Defaults to true/enabled, set to false for development logs to be a single line. Leave unset for more readable logs at the expense of more terminal scrolling.
- `SENTRY_DSN`: Client key for Sentry exception logging.
- `SENTRY_ENV`: Sentry environment for the application. Defaults to 'unknown' if unset.
- `TACOS_SOURCE`: If set, this value is sent to TACOS (as the `sourceSystem` value) to distinguish which application
instance is sending what search traffic. Defaults to "unset" if not defined.
- `TACOS_URL`: The GraphQL endpoint for the [TACOS API](https://github.com/mitlibraries/tacos/). When set, the
  application will log search terms to TACOS (and eventually return suggested resources that TACOS detects).
- `TIMDEX_INDEX`: Name of the index, or alias, to provide to the GraphQL endpoint. Defaults to `nil` which will let TIMDEX determine the best index to use. Wildcard values can be set, for example `rdi*` would search any indexes that begin with `rdi` in the underlying OpenSearch instance behind TIMDEX.
- `TIMDEX_SOURCES`: Comma-separated list of sources to display in the advanced-search source selection element. This
  overrides the default which is set in ApplicationHelper.
- `TURNSTILE_SECRET`: The Cloudflare Turnstile secret key used to verify challenge responses. If not set, bot challenge protection is disabled.
- `TURNSTILE_SITEKEY`: The Cloudflare Turnstile site key used to render the challenge widget. If not set, bot challenge protection is disabled.

#### Test Environment-only Variables

- `SPEC_REPORTER`: Optional variable. If set, enables spec reporter style output from tests rather than minimal output.
- `TACOS_HOST`: Test Env only. Used to ensure the VCR cassettes can properly scrub specific host data to make sure we
get the same cassettes regardless of which host was used to generate the cassettes. This should be set to the hostname
that matches `TACOS_URL`. Ex: If `TACOS_URL` is `http://localhost:3001/graphql` then `TACOS_HOST` should be
`localhost:3001`.
- `TIMDEX_HOST`: Test Env only. Used to ensure the VCR cassettes can properly scrub specific host data to make sure we get the same cassettes regardless of which host was used to generate the cassettes. This should be set to the host name that matches `TIMDEX_GRAPHQL`. Ex: If `TIMDEX_GRAPHQL` is `https://www.example.com/graphql` then `TIMDEX_HOST` should be `www.example.com`.

### Generating VCR Cassettes

When generating new cassettes for timdex-ui, update `.env.test` to have appropriate values for your test for `TIMDEX_GRAPHQL` and `TIMDEX_HOST`. This will allow the cassettes to be generated from any TIMDEX source with the data you need, but be sure to set them back to the original values after the cassette are generated. When the values are not set to the "fake" values we normally store, many tests will fail due to how the cassettes re-write values to normalize what we store.

If you need to regenerate any cassettes for interactions with Libkey, you will need to temporarily assign real values for the `LIBKEY_ID` and `LIBKEY_KEY` variables. These should also be reset back to the fake values after regenerating cassettes.

`.env.test` should be commited to the repository, but should not include real values for a TIMDEX source even though they are not secrets. We want to use fake values to allow us to normalize our cassettes without forcing us to always generate them from a single TIMDEX source.

### Updating GraphQL Schema

The schema for the GraphQL endpoint can be found at `/config/schema/schema.json`. This schema is used by the graphql-client gem, and so must be kept in sync with the Timdex GraphQL API. Updating the schema can be accomplished via the following command in the console:

```ruby
GraphQL::Client.dump_schema(TimdexBase::HTTP, 'config/schema/schema.json')
```

### Development containers (aka devcontainers)

This repository provides [devcontainers](https://containers.dev). Rather than taking the time to configure your local
environment, consider using the provided devcontainers. You can still use your prefered code editors as if you were
working locally, but all execution of code will happen in containers in a way that will be consistent across all
developers using these containers.

#### VScode

[VScode can detect and manage devcontainers](https://code.visualstudio.com/docs/devcontainers/containers)
for you. It can build and reopen the code in the container and then the terminal within VScode will execute
commands in the container.

This requires a functional Docker environment and the [VScode Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers).

#### Non-VScode

If you prefer an editor other than VSCode, you can manage [Dev Containers from the CLI](https://containers.dev/supporting#devcontainer-cli) or look to see if your chosen editor may have direct support for Dev Containers.

[DevPod](https://github.com/loft-sh/devpod) is also something to consider. It provides a VScode-via-web-browser-in-a-box
as well as allowing you to use whatever editor you want and only using DevPod to start/stop the containers and run your
terminals. Local for editor, DevPod managed Dev Container for everything else.
