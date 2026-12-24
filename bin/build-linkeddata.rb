#!/usr/bin/env ruby

require 'bundler/setup'
require 'fileutils'
require_relative '../models'
Bundler.require(:linkeddata)

# Load the schema.org context data
JSON::LD::Context.add_preloaded(
  'http://schema.org/',
  JSON::LD::Context.new.parse('schema_org_context.json')
)

FileUtils.mkdir_p("public/libraries")

Library.order(:key).eager(:latest_version, :license).all.each do |library|
  newest = library.latest_version

  jsonld = {
      '@context' => 'http://schema.org/',
      '@type' => 'SoftwareApplication',
      'name' => library.name,
      'description' => library.sentence,
      'url' => library.website,
      'author' => {
        '@type' => 'Person',
        'name' => library.author_name,
      },
      'applicationCategory' => library.category,
      'operatingSystem' => 'Arduino',
      'downloadUrl' => newest.url,
      'softwareVersion' => newest.version,
      'fileSize' => newest.size.to_i / 1024,
  }

  if newest.released_at
    jsonld['datePublished'] = newest.released_at.strftime('%Y-%m-%d')
  end

  if library.license_name
    jsonld['license'] = "https://spdx.org/licenses/"+library.license_name
  end

  File.open("public/libraries/#{library.key}.json", 'wb') do |file|
    file.write JSON.pretty_generate(jsonld)
  end

  RDF::Turtle::Writer.open("public/libraries/#{library.key}.ttl") do |writer|
    JSON::LD::API.toRdf(jsonld) do |statement|
      writer << statement
    end
  end
end


FileUtils.mkdir_p("public/authors")

Author.order(:username).each do |author|
  jsonld = {
      '@context' => 'http://schema.org/',
      '@type' => 'Person',
      'name' => author.to_s,
      'sameAs' => [author.github_url]
  }

  jsonld['url'] = author.homepage unless author.homepage.nil?
  jsonld['homeLocation'] = author.location unless author.location.nil?

  File.open("public/authors/#{author.username}.json", 'wb') do |file|
    file.write JSON.pretty_generate(jsonld)
  end

  RDF::Turtle::Writer.open("public/authors/#{author.username}.ttl") do |writer|
    JSON::LD::API.toRdf(jsonld) do |statement|
      writer << statement
    end
  end
end
