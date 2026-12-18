require 'test_helper'
require_relative '../../lib/tasks/evaluation_collector'

class EvaluationCollectorTest < ActiveSupport::TestCase
  def with_collection
    root = Rails.root.join('tmp/evaluation')
    root.mkpath
    Dir.mktmpdir('test-', root) do |dir|
      input = Pathname(dir).join('input.json')
      input.write([{ id: 'case', query: 'architecture', kind: 'topical' }].to_json)
      output = Pathname(dir).join('run')
      ClimateControl.modify(FEATURE_PAGINATION_LOAD_MORE: 'true', ALL_TAB_RESULTS_PER_SOURCE: '3') do
        yield EvaluationCollector.new(input, output), output.join('snapshot.json')
      end
    end
  end

  test 'exports both ordered inputs to rerank beyond the display limit and restores the cache' do
    previous = Rails.cache
    primo = { api: 'primo', identifier: 'a', score: '1.5', title: 'First', creators: [{ value: 'P' }], links: [] }
    timdex = { api: 'timdex', identifier: 'a', score: 4, title: 'Second', creators: [{ 'value' => 'T' }] }
    stub_sources([primo, primo, primo.merge(identifier: 'b')], [timdex])
    with_collection do |collector, path|
      capture_io { collector.run }
      row = JSON.parse(path.read).fetch('cases').first
      assert_equal %w[a b], row.fetch('primo').pluck('id')
      assert_equal ['P'], row.dig('primo', 0, 'creators')
      assert_equal ['T'], row.dig('timdex', 0, 'creators')
      assert_equal '1.5', row.dig('primo', 0, 'score')
      assert_equal 4, row.dig('timdex', 0, 'score')
      assert_raises(Errno::EEXIST) { collector.run }
    end
    assert_same previous, Rails.cache
  end

  test 'a successful empty search is preserved' do
    stub_sources([], [])
    with_collection do |collector, path|
      capture_io { collector.run }
      row = JSON.parse(path.read).fetch('cases').first
      assert_equal [], row.fetch('primo')
      assert_equal [], row.fetch('timdex')
    end
  end

  test 'a backend error checkpoints an excluded case and fails the task' do
    stub_sources([], [], [{ 'message' => 'Example error' }])
    with_collection do |collector, path|
      capture_io { assert_raises(SystemExit) { collector.run } }
      assert_equal 'Backend error', JSON.parse(path.read).dig('cases', 0, 'error')
    end
  end

  private

  def stub_sources(primo, timdex, errors = nil)
    SearchController.any_instance.expects(:fetch_primo_data).with(offset: 0, per_page: 3)
                    .returns(results: primo, hits: primo.size, errors: errors)
    SearchController.any_instance.expects(:fetch_timdex_data).with(offset: 0, per_page: 3)
                    .returns(results: timdex, hits: timdex.size, errors: nil)
  end
end
