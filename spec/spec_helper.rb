ENV['DATABASE_URL'] = 'sqlite::memory:'

require 'bundler/setup'
require_relative '../db'

Sequel.extension :migration
Sequel::Migrator.run(DB, File.join(__dir__, '..', 'migrate'))

require_relative '../models'

FIXTURES_DIR = File.join(__dir__, 'fixtures')

Dir[File.join(__dir__, 'support', '*.rb')].sort.each { |file| require file }

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed

  # Run each example inside a transaction that is rolled back afterwards
  config.around(:each) do |example|
    DB.transaction(rollback: :always, auto_savepoint: true) { example.run }
  end
end
