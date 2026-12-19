# Minimal helpers for creating valid records in specs
module Factories
  def create_author(username: 'adafruit', **attrs)
    Author.create(username: username, **attrs)
  end

  def create_library(key: 'rtclib', name: 'RTClib', author: nil, **attrs)
    author ||= Author.find(username: 'adafruit') || create_author
    Library.create(
      key: key,
      name: name,
      category: 'Timing',
      types: ['Contributed'],
      architectures: ['*'],
      author_id: author.id,
      github_owner: author.username,
      github_name: name,
      **attrs
    )
  end

  def create_version(library, version, position: 0, **attrs)
    Version.create(library_id: library.id, version: version, position: position, **attrs)
  end
end

RSpec.configure do |config|
  config.include Factories
end
