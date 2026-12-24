#!/usr/bin/env ruby

require 'bundler/setup'
require_relative '../models'
require_relative '../lib/render'

libraries = Library.order(:key)
authors = Author.order(:username).eager(:libraries).all

# The libraries in each of the sections, used by the menus and the homepage too
@count = libraries.count
@types = libraries.type_names.to_h { |name| [name, libraries.with_type(name).all] }
@categories = libraries.category_names.to_h { |name| [name, libraries.in_category(name).all] }
@architectures = libraries.architecture_names.to_h { |name| [name, libraries.with_architecture(name).all] }
@licenses = libraries.license_names.to_h { |name| [name, libraries.with_license(name).all] }
@author_count = authors.count

render(
  'index.html',
  :index,
  :title => "Arduino Library List",
  :description => "A catalogue of the #{@count} Arduino Libraries",
  :rss_url => "https://www.arduinolibraries.info/feed.xml",
  :most_recent => Library.most_recent.limit(10).eager(:latest_version).all,
  :most_stars => Library.most_starred.limit(10).all,
  :most_forked => Library.most_forked.limit(10).all
)

render(
  'libraries/index.html',
  :list,
  :title => 'All Libraries',
  :synopsis => "A list of the <i>#{@count}</i> "+
               "libraries registered in the Arduino Library Manager.",
  :libraries => libraries.all
)

@types.each_pair do |type,libraries|
  render(
    "types/#{type.keyize}/index.html",
    :list,
    :title => type,
    :synopsis => "A list of the <i>#{libraries.count}</i> "+
                 "libraries of the type #{type}.",
    :libraries => libraries
  )
end

@categories.each_pair do |category,libraries|
  render(
    "categories/#{category.keyize}/index.html",
    :list,
    :title => category,
    :synopsis => "A list of the <i>#{libraries.count}</i> "+
                 "libraries in the category #{category}.",
    :libraries => libraries
  )
end

@architectures.each_pair do |architecture,libraries|
  render(
    "architectures/#{architecture.keyize}/index.html",
    :list,
    :title => architecture.capitalize,
    :synopsis => "A list of the <i>#{libraries.count}</i> "+
                 "libraries in the architecture #{architecture}.",
    :libraries => libraries
  )
end

# A page listing each spelling of the architectures separately (AVR and avr),
# to help find mistakes in the index
variants = {}
libraries.each do |library|
  library.architectures.grep(Library::ARCHITECTURE_NAME).each do |architecture|
    variants[architecture] ||= []
    variants[architecture] << library
  end
end

render(
  "architecture-variants.html",
  :architecture_variants,
  :title => "List of library architecture variants",
  :architectures => variants.sort_by { |name, libraries| [-libraries.count, name] }
)

@licenses.each_pair do |license,libraries|
  render(
    "licenses/#{license.keyize}/index.html",
    :list,
    :title => license.gsub('-',' '),
    :synopsis => "A list of the <i>#{libraries.count}</i> "+
                 "libraries that are licensed with the #{link_to_license(license)} license.",
    :libraries => libraries
  )
end

render(
  "authors/index.html",
  :authors,
  :title => "List of Aurduino Library Authors",
  :authors => authors
)

authors.each do |author|
  render(
    "authors/#{author.username}/index.html",
    :author,
    :title => author.to_s,
    :author => author,
    :jsonld => File.read("public/authors/#{author.username}.json", encoding: 'UTF-8')
  )
end

libraries.eager(:author, :license, :recent_versions).all.each do |library|
  render(
    "libraries/#{library.key}/index.html",
    :show,
    :title => library.name,
    :description => library.sentence,
    :jsonld => File.read("public/libraries/#{library.key}.json", encoding: 'UTF-8'),
    :library => library
  )
end
