# Loaded only in the standalone collection process. The All-tab cache state
# contains both deduplicated inputs to rerank, before display truncation.
class EvaluationCollector
  class CaptureCache < ActiveSupport::Cache::MemoryStore
    attr_reader :state

    def write(key, value, ...)
      @state = value if key.to_s.end_with?("/#{MergedSearchService::LOAD_MORE_CACHE_NAMESPACE}")
      super
    end
  end

  FIELDS = %i[title score source contributors year format summary subjects doi pmid issn frbr_group_id].freeze

  def initialize(input, output)
    @queries = JSON.parse(File.read(input), symbolize_names: true)
    @dir = Pathname(output).expand_path
    @depth = Integer(ENV.fetch('ALL_TAB_RESULTS_PER_SOURCE', '50'))
    validate!
  end

  def run
    @dir.parent.mkpath
    @dir.mkdir
    snapshot = { version: SecureRandom.uuid, capture: provenance, cases: [] }
    @queries.each do |query|
      result = collect(query)
      snapshot[:cases] << result
      checkpoint(snapshot)
      log_result(query[:id], result)
    end
    abort 'Incomplete capture. See snapshot.json for failed cases.' if snapshot[:cases].any? { |row| row[:error] }
  end

  private

  def log_result(id, result)
    puts "#{id}  #{result[:error] || "Primo #{result[:primo].size} / TIMDEX #{result[:timdex].size}"}"
  end

  def validate!
    raise 'Use a new directory under tmp/evaluation/' unless @dir.to_s.start_with?("#{Rails.root}/tmp/evaluation/")
    raise 'Expected positive depth and nonempty cases' unless @depth.positive? && @queries.is_a?(Array) && @queries.any?
    raise 'Duplicate case ID' unless @queries.pluck(:id).uniq.size == @queries.size

    @queries.each { |row| validate_case!(row) }
  end

  def validate_case!(row)
    raise 'Invalid case' unless [row[:id], row[:query]].all? { |v| v.is_a?(String) && v.present? }
    raise 'Invalid kind' unless %w[topical known].include?(row[:kind])
    raise 'Invalid mode' unless QueryBuilder::VALID_QUERY_MODES.include?(row.fetch(:query_mode, 'keyword'))
  end

  def provenance
    { revision: `git rev-parse HEAD`.strip, environment: Rails.env, depth: @depth,
      primo_host: URI(ENV.fetch('PRIMO_API_URL')).host, timdex_host: URI(ENV.fetch('TIMDEX_GRAPHQL')).host,
      index: ENV.fetch('TIMDEX_INDEX', nil), fulltext: Feature.enabled?(:timdex_fulltext),
      global_scoring: Feature.enabled?(:global_scoring), tab: 'all', boolean: 'AND' }
  end

  def checkpoint(snapshot)
    temp = @dir.join('snapshot.tmp')
    temp.write(JSON.pretty_generate(snapshot))
    temp.rename(@dir.join('snapshot.json'))
  end

  def collect(query)
    row = query.slice(:id, :query, :intent, :kind, :targets).merge(
      query_mode: query.fetch(:query_mode, 'keyword'), captured_at: Time.now.utc.iso8601
    )
    row.merge(export(request_state(row)))
  rescue StandardError => e
    warn "#{query[:id]} failed (#{e.class})"
    row.merge(error: e.class.name)
  end

  def export(state)
    return { error: 'Backend error' } if state[:errors].present?

    { primo: candidates(state.fetch(:primo_results)), timdex: candidates(state.fetch(:timdex_results)),
      hits: state.slice(:primo_hits, :timdex_hits) }
  end

  def request_state(row)
    previous = Rails.cache
    Rails.cache = cache = CaptureCache.new
    perform_request(row)
    cache.state || raise('Missing All-tab cache state')
  ensure
    Rails.cache = previous
  end

  def perform_request(row)
    session = ActionDispatch::Integration::Session.new(Rails.application)
    session.host! 'localhost'
    # Request one displayed result to stop after a single source chunk.
    session.get '/results', params: { tab: 'all', q: row[:query], queryMode: row[:query_mode], load_count: 1 }
    raise "HTTP #{session.response.status}" unless session.response.successful?
  end

  def candidates(records)
    records.map do |record|
      id = record[:identifier] || record[:sourceLink] || record[:source_link] || record.fetch(:title)
      creators = Array(record[:creators]).filter_map { |creator| creator[:value] || creator['value'] }
      record.slice(*FIELDS).merge(id: id.to_s, creators: creators)
    end
  end
end
