#!/usr/bin/env ruby

require 'bundler/setup'
require 'find'
require 'nokogiri'
require 'time'
require_relative '../models'

# The release date of the newest version of each library
release_dates = Library.most_recent.select_hash(
  Sequel[:libraries][:key], Sequel[:latest_version][:released_at]
)

File.open('public/sitemap.xml', 'wb') do |file|
  builder = Nokogiri::XML::Builder.new
  builder.urlset(
    'xmlns' => 'http://www.sitemaps.org/schemas/sitemap/0.9',
    'xmlns:xsi' => 'http://www.w3.org/2001/XMLSchema-instance',
    'xsi:schemaLocation' => 'http://www.sitemaps.org/schemas/sitemap/0.9 http://www.sitemaps.org/schemas/sitemap/0.9/sitemap.xsd'
  ) {
    Find.find('public') do |path|
      next unless File.file?(path) and path.match(/\.html$/)
      path.sub!(%r|^public|, '')
      path.sub!(%r|/index\.html$|, '')
      path = '/' if path.empty?
      
      builder.url do
        builder.loc("https://www.arduinolibraries.info" + path)
        if path =~ %r|/libraries/(.+)|
          if release_dates[$1]
            builder.lastmod(release_dates[$1].iso8601)
          end
        elsif path == '/'
          builder.lastmod(Time.now.utc.iso8601)
          builder.changefreq('daily')
        end
      end
    end
  }

  file.write builder.to_xml
end
