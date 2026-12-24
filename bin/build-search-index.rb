#!/usr/bin/env ruby

require 'bundler/setup'
require_relative '../models'

# Extract the fields we want in the search index
index = Library.order(:key).map do |library|
  {
    :key => library.key,
    :name => library.name,
    :sentence => library.sentence
  }
end

File.open('public/search-index.json', 'wb') do |file|
  file.write index.to_json
end
