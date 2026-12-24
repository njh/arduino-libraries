require 'csv'
require 'json'
require 'nokogiri'
require_relative 'helpers'

#
# Loads the Arduino Library Manager index (library_index.json) into the database
#
# Entries in the index are grouped into libraries using a key derived from
# the library name. The library's metadata is taken from its newest version.
#
# Libraries are skipped if they are not hosted on GitHub or are marked as
# disabled in repos_extras.csv. Libraries and versions that are no longer
# in the index are deleted, along with any authors that no longer have
# any libraries.
#
class ArduinoIndexLoader
  EMAIL_REGEXP = /\s*<.*>\s*/
  GITHUB_REGEXP = %r{https?://github\.com/([\w\-]+)/([\w\-]+)(\.git)?}i
  TYPE_RENAMES = { 'Arduino' => 'Official' }.freeze
  DEFAULT_CATEGORY = 'Uncategorized'

  attr_reader :stats, :invalid_licenses

  def self.load_files(index_path, repos_extras_path, output: $stdout)
    entries = JSON.parse(File.read(index_path, encoding: 'UTF-8'))['libraries']
    repos_extras = CSV.read(repos_extras_path, headers: true, encoding: 'UTF-8').map(&:to_h)
    loader = new(entries, repos_extras, output: output)
    loader.run
    loader
  end

  # entries:      the 'libraries' array from library_index.json
  # repos_extras: rows from repos_extras.csv, as hashes with the keys
  #               'key', 'type', 'username' and 'reponame'
  def initialize(entries, repos_extras = [], output: $stdout)
    @entries = entries
    @output = output
    @stats = Hash.new(0)
    @invalid_licenses = Hash.new(0)
    @author_names = {}
    parse_repos_extras(repos_extras)
  end

  def run
    DB.transaction do
      preload
      seen_ids = group_by_key.map { |key, entries| load_library(key, entries) }.compact
      update_author_names
      delete_missing_libraries(seen_ids)
      delete_orphaned_authors
    end
    print_summary
  end

  private

  def parse_repos_extras(rows)
    @disabled = []
    @overrides = {}
    rows.each do |row|
      if row['type'] == 'disabled'
        @disabled << row['key']
      else
        @overrides[row['key']] = row
      end
    end
  end

  def preload
    @libraries = Library.eager(:versions).all.to_h { |l| [l.key, l] }
    @authors = Author.to_hash(:username)
    @licenses = License.all.to_h { |l| [l.spdx_id.downcase, l] }
    @output.puts "Warning: the licenses table is empty" if @licenses.empty?
  end

  def group_by_key
    groups = {}
    @entries.each do |entry|
      key = entry['name'].to_s.keyize
      next if key.empty?

      if @disabled.include?(key)
        @stats[:disabled] += 1
        next
      end

      (groups[key] ||= []) << entry
    end
    groups
  end

  # Returns the id of the library, or nil if it was skipped
  def load_library(key, entries)
    entries = newest_first(entries)
    newest = entries.first

    owner, name = github_repository(key, newest)
    if owner.nil?
      log_not_github(newest)
      return nil
    end

    author_name = strip_email(newest['author'])
    library = @libraries[key] || Library.new(key: key)
    library.set(
      name: newest['name'],
      author_name: author_name,
      maintainer_name: strip_email(newest['maintainer']),
      sentence: newest['sentence'] && strip_html(newest['sentence']),
      paragraph: newest['paragraph'],
      website: fix_url(newest['website']),
      repository_url: newest['repository'],
      category: blank?(newest['category']) ? DEFAULT_CATEGORY : newest['category'],
      types: (newest['types'] || []).map { |type| TYPE_RENAMES.fetch(type, type) }.uniq,
      architectures: newest['architectures'] || [],
      author_id: find_author(owner, author_name).id,
      github_owner: owner,
      github_name: name,
      license_id: find_license(newest['license'])&.id
    )
    reset_github_data(library) if repository_changed?(library)
    save_and_count(library, :libraries)
    sync_versions(library, entries)

    library.id
  end

  # Sort newest first and remove duplicate version numbers
  # If the same version appears twice, the one later in the index wins
  def newest_first(entries)
    entries.each_with_index
           .sort_by { |entry, index| [Version.sort_key(entry['version']), index] }
           .reverse
           .map(&:first)
           .uniq { |entry| entry['version'] }
  end

  # Work out the GitHub repository owner and name for a library
  def github_repository(key, entry)
    return nil unless entry['repository'] =~ GITHUB_REGEXP

    owner, name = $1, $2
    override = @overrides[key] || {}
    owner = override['username'] unless blank?(override['username'])

    if !blank?(override['reponame'])
      name = override['reponame']
    elsif fix_url(entry['website']) =~ %r{github\.com/#{Regexp.escape(owner)}/([\w\-\.]+)}i
      # If the website is on GitHub, prefer the repository name from that
      name = $1
    end

    [owner, name]
  end

  def log_not_github(entry)
    @stats[:not_github] += 1
    host = case entry['repository']
           when %r{^https?://bitbucket\.org}i then 'BitBucket project'
           when %r{^https?://gitlab\.com/}i then 'GitLab project'
           else "project that isn't on GitHub"
           end
    @output.puts "Ignoring #{host}: #{entry['name']}"
  end

  # The author is the GitHub user or organisation that owns the repository
  def find_author(owner, author_name)
    author = @authors[owner.downcase] ||= Author.new(username: owner, name: author_name)
    save_and_count(author, :authors)
    @author_names[author.username] = author_name
    author
  end

  # An author's name is taken from the last of their libraries in the index
  # Set it once, after all the libraries are loaded, so it isn't
  # changed back and forth for authors with differently named libraries
  def update_author_names
    @author_names.each_pair do |username, name|
      author = @authors[username]
      author.name = name
      save_and_count(author, :authors)
    end
  end

  def find_license(spdx_id)
    return nil if blank?(spdx_id)

    license = @licenses[spdx_id.strip.downcase]
    @invalid_licenses[spdx_id] += 1 if license.nil?
    license
  end

  def repository_changed?(library)
    !library.new? && library.changed_columns.intersect?([:github_owner, :github_name])
  end

  # Data fetched from a library's old repository is no longer correct,
  # so clear it, so that it is fetched again from the new one
  def reset_github_data(library)
    library.set(stargazers_count: nil, forks_count: nil, github_license: nil, github_fetched_at: nil)
    library.versions_dataset.update(git_tag: nil, git_sha: nil, released_at: nil, github_fetched_at: nil)
  end

  def sync_versions(library, entries)
    existing = library.versions.to_h { |v| [v.version, v] }
    entries.each_with_index do |entry, position|
      version = existing.delete(entry['version']) ||
                Version.new(library_id: library.id, version: entry['version'])
      version.set(
        position: position,
        url: entry['url'],
        archive_file_name: entry['archiveFileName'],
        size: entry['size'],
        checksum: entry['checksum']
      )
      save_and_count(version, :versions)
    end

    existing.each_value do |version|
      version.delete
      @stats[:versions_deleted] += 1
    end
  end

  def delete_missing_libraries(seen_ids)
    @stats[:libraries_deleted] = Library.exclude(id: seen_ids).delete
  end

  def delete_orphaned_authors
    @stats[:authors_deleted] = Author.exclude(id: Library.select(:author_id)).delete
  end

  # Save a model, if it has changed, and count whether it was created or updated
  def save_and_count(model, name)
    if model.new?
      model.save
      @stats[:"#{name}_created"] += 1
    elsif model.save_changes
      @stats[:"#{name}_updated"] += 1
    end
  end

  def print_summary
    { libraries: Library, versions: Version, authors: Author }.each_pair do |name, model|
      @output.puts format(
        '%-10s %6d total, %5d created, %5d updated, %5d deleted',
        "#{name.capitalize}:", model.count,
        @stats[:"#{name}_created"], @stats[:"#{name}_updated"], @stats[:"#{name}_deleted"]
      )
    end
    @output.puts "Skipped: #{@stats[:disabled]} disabled entries, #{@stats[:not_github]} libraries not on GitHub"

    unless @invalid_licenses.empty?
      list = @invalid_licenses.sort_by { |id, count| [-count, id] }.map { |id, count| "#{id} (#{count})" }
      @output.puts "Ignored #{@invalid_licenses.size} invalid licences: #{list.join(', ')}"
    end
  end

  def strip_email(str)
    str&.gsub(EMAIL_REGEXP, '')
  end

  def blank?(str)
    str.nil? || str.strip.empty?
  end
end
