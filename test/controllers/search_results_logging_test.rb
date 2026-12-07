require 'test_helper'

class SearchResultsLoggingTest < ActiveSupport::TestCase
  setup do
    @controller = SearchController.new
    @controller.request = ActionDispatch::TestRequest.create
    @controller.response = ActionDispatch::TestResponse.new
    @controller.stubs(:action_name).returns('results')
    @controller.instance_variable_set(:@enhanced_query, { q: 'climate' })
    @controller.instance_variable_set(:@active_tab, 'all')
    @results = [
      { api: 'primo', identifier: 'alma123' },
      { api: 'timdex', identifier: 'dspace:456' },
      { api: 'primo', identifier: nil },
      { api: 'timdex', identifier: 'alma:789' }
    ]
    @controller.instance_variable_set(:@results, @results)
  end

  test 'logs both APIs in response order without renumbering missing IDs' do
    payload = log_payload

    assert_equal 'search_results_response', payload[:event_type]
    assert_equal 1, payload[:event_version]
    assert_equal 'climate', payload[:searchterm]
    assert_equal 'success', payload[:search_outcome]
    assert_equal 'initial', payload[:response_kind]
    assert_equal 3, payload[:returned_results_count]
    assert_equal [
      { api: 'primo', record_id: 'alma123', position: 1 },
      { api: 'timdex', record_id: 'dspace:456', position: 2 },
      { api: 'timdex', record_id: 'alma:789', position: 4 }
    ], payload[:returned_results]
  end

  test 'records the algorithm selected by the combined search path' do
    assert_nil log_payload[:merge_algorithm]
    [true, false].each do |load_more|
      ClimateControl.modify(ALL_TAB_SCORER: 'ZSCORE') do
        @controller.instance_variable_set(:@pagination_load_more_enabled, load_more)
        MergedSearchService.any_instance.stubs(:fetch).returns({ results: [], append_results: [] })
        @controller.send(:load_all_results)

        assert_equal(load_more ? 'zscore' : 'legacy_zipper', log_payload[:merge_algorithm])
      end
    end
  end

  test 'combined Turbo response logs only appended records at their overall positions' do
    @controller.request.accept = 'text/vnd.turbo-stream.html'
    @controller.instance_variable_set(:@append_results, @results.last(2))

    assert_equal 'append', log_payload[:response_kind]
    assert_equal [{ api: 'timdex', record_id: 'alma:789', position: 4 }], log_payload[:returned_results]
  end

  test 'FRBR group IDs stay attached to the returned record in HTML and Turbo' do
    @results.first[:frbr_group_id] = 'group-123'
    entry = { api: 'primo', record_id: 'alma123', frbr_group_id: 'group-123', position: 1 }
    assert_equal entry, log_payload[:returned_results].first
    refute log_payload.key?(:frbr_group_ids)
    refute log_payload[:returned_results].second.key?(:frbr_group_id)

    @controller.request = ActionDispatch::TestRequest.create
    @controller.request.accept = 'text/vnd.turbo-stream.html'
    @controller.instance_variable_set(:@append_results, @results.last(2))
    refute(log_payload[:returned_results].any? { |result| result.key?(:frbr_group_id) })

    @controller.instance_variable_set(:@append_results, @results)
    assert_equal entry, log_payload[:returned_results].first
  end

  test 'JSON logs the full response even when an append slice exists' do
    @controller.request.accept = 'application/json'
    @controller.instance_variable_set(:@append_results, [])

    assert_equal 3, log_payload[:returned_results_count]
  end

  test 'source specific pages and append responses use pagination positions' do
    @controller.instance_variable_set(:@active_tab, 'primo')
    @controller.instance_variable_set(:@pagination, { start: 21 })
    assert_equal [21, 22, 24], log_payload[:returned_results].pluck(:position)

    @controller.request = ActionDispatch::TestRequest.create
    @controller.request.accept = 'text/vnd.turbo-stream.html'
    @controller.instance_variable_set(:@append_results, @results)
    assert_equal [21, 22, 24], log_payload[:returned_results].pluck(:position)
  end

  test 'HTML errors suppress records while continuation notices can accompany results' do
    @controller.instance_variable_set(:@errors, ['Backend error'])
    assert_equal 'error', log_payload[:search_outcome]
    assert_empty log_payload[:returned_results]

    @controller.instance_variable_set(:@errors, nil)
    @controller.instance_variable_set(:@show_primo_continuation, true)
    assert_equal %w[alma123 dspace:456 alma:789], log_payload[:returned_results].pluck(:record_id)

    @controller.instance_variable_set(:@results, [])
    assert_empty log_payload[:returned_results]
  end

  test 'HTML response suppresses records on error when XML is preferred in Accept' do
    @controller.request.accept = 'application/xml, text/html'
    @controller.response.content_type = 'text/html; charset=utf-8'
    @controller.instance_variable_set(:@errors, ['Backend error'])

    assert_equal Mime[:xml], @controller.request.format
    assert_empty log_payload[:returned_results]
  end

  test 'empty successful responses and HTTP failures have no returned IDs' do
    @controller.instance_variable_set(:@results, [])
    assert_equal 'success', log_payload[:search_outcome]
    assert_empty log_payload[:returned_results]

    @controller.instance_variable_set(:@results, @results)
    @controller.response.status = 500
    assert_equal 'error', log_payload[:search_outcome]
    assert_empty log_payload[:returned_results]
  end

  test 'instrumentation failures suppress loaded records before the response status changes' do
    [
      { status: 500 },
      { exception: ['RuntimeError', 'Rendering failed'] },
      { exception_object: RuntimeError.new('Rendering failed') }
    ].each do |process_action_payload|
      @controller.send(:append_info_to_payload, process_action_payload)

      assert_equal 'error', process_action_payload[:search_outcome]
      assert_empty process_action_payload[:returned_results]
      assert_equal 0, process_action_payload[:returned_results_count]
    end
  end

  private

  def log_payload
    {}.tap { |payload| @controller.send(:append_info_to_payload, payload) }
  end
end
