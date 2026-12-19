#!/usr/bin/env ruby

begin
  require 'rspec/core/rake_task'
  RSpec::Core::RakeTask.new(:spec)
rescue LoadError
end

Dir.glob('tasks/*.rake').each { |r| import r }

task :default => :build
