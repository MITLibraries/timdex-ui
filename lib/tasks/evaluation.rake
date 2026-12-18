namespace :evaluation do
  desc 'Replay All-tab queries into a local reranker snapshot'
  task collect: :environment do
    abort 'Run this task in development only' unless Rails.env.development?

    require_relative 'evaluation_collector'
    ENV['FEATURE_PAGINATION_LOAD_MORE'] = 'true'
    ENV['ALL_TAB_RESULTS_PER_SOURCE'] = ENV.fetch('DEPTH') { ENV.fetch('ALL_TAB_RESULTS_PER_SOURCE', '50') }
    EvaluationCollector.new(ENV.fetch('INPUT'), ENV.fetch('OUTPUT')).run
  end
end
