#!/usr/bin/env ruby

require 'bundler/setup'
require 'time'
require 'tilt'
require_relative '../models'

libraries = Library.most_recent.limit(50).eager(:latest_version).all

template = Tilt::ErubiTemplate.new("views/feed.xml.erb", :escape_html => true)
  
File.open('public/feed.xml', 'wb') do |file|
  file.puts template.render(self,
    :libraries => libraries,
    :self_url => "https://www.arduinolibraries.info/feed.xml",
    :pub_date => Time.now.iso8601.to_s
  )
end
