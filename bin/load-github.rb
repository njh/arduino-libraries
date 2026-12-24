#!/usr/bin/env ruby
#
# Load data from the GitHub API into the database
#
# Usage: bin/load-github.rb [repos] [users] [releases]
# With no arguments, all three are loaded.
#

require 'bundler/setup'
require_relative '../models'
require_relative '../lib/github_api'
require_relative '../lib/github_loader'

STEPS = %w[repos users releases].freeze
steps = ARGV.empty? ? STEPS : ARGV
unknown = steps - STEPS
abort "Unknown argument: #{unknown.join(', ')} (expected #{STEPS.join(', ')})" unless unknown.empty?

if ENV['GITHUB_API_TOKEN'].to_s.empty?
  warn "Warning: GITHUB_API_TOKEN is not set, so GitHub only allows 60 requests an hour"
end

loader = GithubLoader.new(GithubApi.new)
begin
  steps.each { |step| loader.send("load_#{step}") }
rescue GithubApi::Error => e
  warn e.message
  warn "Stopped, but everything fetched so far has been saved"
  exit_status = 1
ensure
  loader.print_summary
end
exit(exit_status || 0)
