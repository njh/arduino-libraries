#!/usr/bin/env ruby

require 'dotenv'

# Load settings such as GITHUB_API_TOKEN from .env into ENV. Every task gets them,
# including the scripts that tasks run. Variables already set are not changed.
Dotenv.load(File.join(__dir__, '.env'))

begin
  require 'rspec/core/rake_task'
  RSpec::Core::RakeTask.new(:spec)
rescue LoadError
end

Dir.glob('tasks/*.rake').each { |r| import r }

task :default => :build
