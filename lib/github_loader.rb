require 'time'
require_relative 'helpers'

#
# Loads data from the GitHub API into the database:
#
#  - repositories: star and fork counts, and the licence GitHub detected
#  - users: the name, homepage, location and company on each author's profile
#  - releases: the git tag, commit and commit date of each library version
#
# Each repository, user and version is only fetched once. Progress is saved
# as it goes, so it can be stopped and started again, for example after
# hitting the API rate limit.
#
class GithubLoader
  # Release dates are only looked up for the versions shown on the website,
  # to limit the number of requests to the GitHub API
  VERSION_LIMIT = Library::RECENT_VERSIONS

  attr_reader :stats

  # api: a GithubApi, or anything else with the same get(path, params) method
  def initialize(api, output: $stdout)
    @api = api
    @output = output
    @stats = Hash.new(0)
    @tags = {}
  end

  def run
    load_repos
    load_users
    load_releases
  end

  def load_repos
    pending = Library.where(github_fetched_at: nil).order(:key).all
    # A few libraries share a repository, so only fetch it once
    pending.group_by { |library| library.github_full_name.downcase }.each_value do |libraries|
      full_name = libraries.first.github_full_name
      @output.puts "Fetching repository: #{full_name}"
      json = @api.get("/repos/#{full_name}")
      not_found('repository', full_name) if json.nil?
      Library.where(id: libraries.map(&:id)).update(self.class.repo_attributes(json).merge(github_fetched_at: Time.now))
      @stats[:repos] += 1
    end
  end

  def load_users
    Author.where(github_fetched_at: nil).order(:username).all.each do |author|
      @output.puts "Fetching user: #{author.username}"
      json = @api.get("/users/#{author.username}")
      not_found('user', author.username) if json.nil?
      Author.where(id: author.id).update(self.class.user_attributes(json, author.username).merge(github_fetched_at: Time.now))
      @stats[:users] += 1
    end
  end

  def load_releases
    pending = Version.where(github_fetched_at: nil)
                     .where(Sequel[:position] < VERSION_LIMIT)
                     .eager(:library)
                     .order(:library_id, :position)
                     .all
    pending.group_by(&:library_id).each_value do |versions|
      library = versions.first.library
      tags = tags_for(library)
      versions.each do |version|
        load_release(library, version, tags)
      end
    end
  end

  def print_summary
    @output.puts format(
      'GitHub: fetched %d repositories, %d users and %d releases (%d without a matching tag), using %d API requests',
      @stats[:repos], @stats[:users], @stats[:releases], @stats[:tags_not_found], @api.request_count
    )
    @output.puts "Not found on GitHub: #{@stats[:not_found]}" if @stats[:not_found] > 0
  end

  def self.repo_attributes(json)
    return { stargazers_count: nil, forks_count: nil, github_license: nil } if json.nil?

    {
      stargazers_count: json['stargazers_count'],
      forks_count: json['forks_count'],
      github_license: json.dig('license', 'spdx_id')
    }
  end

  def self.user_attributes(json, username)
    return { profile_name: nil, homepage: nil, location: nil, company: nil } if json.nil?

    # Only use the profile name if it says more than the username
    name = json['name']&.strip
    name = nil if name.nil? || name.empty? || name == username
    {
      profile_name: name,
      homepage: fix_url(json['blog']),
      location: json['location'],
      company: json['company']
    }
  end

  def self.commit_attributes(json, tag)
    date = json.dig('commit', 'committer', 'date')
    {
      git_tag: tag,
      git_sha: json['sha'],
      released_at: date && Time.iso8601(date)
    }
  end

  # Find the tag for a version, allowing a 'v' or '_' prefix and a missing '.0' on the end
  # The first matching tag is used, in the order that GitHub lists them
  def self.find_tag(tags, version)
    exact = /\Av?_?#{Regexp.escape(version)}\z/i
    short = /\Av?_?#{Regexp.escape(version.sub(/\.0\z/, ''))}\z/i
    tags.find { |tag| tag =~ exact || tag =~ short }
  end

  private

  def load_release(library, version, tags)
    attributes = { github_fetched_at: Time.now }
    tag = tags && self.class.find_tag(tags, version.version)
    if tag.nil?
      @stats[:tags_not_found] += 1
    else
      @output.puts "Fetching commit: #{library.github_full_name} #{tag}"
      json = @api.get("/repos/#{library.github_full_name}/commits/#{tag}")
      if json.nil?
        not_found('commit', "#{library.github_full_name} #{tag}")
      else
        attributes.merge!(self.class.commit_attributes(json, tag))
        @stats[:releases] += 1
      end
    end
    Version.where(id: version.id).update(attributes)
  end

  # The names of the tags in a repository, or nil if it wasn't found
  def tags_for(library)
    full_name = library.github_full_name
    @tags.fetch(full_name.downcase) do
      @output.puts "Fetching tags: #{full_name}"
      json = @api.get("/repos/#{full_name}/tags", per_page: 100)
      not_found('repository', full_name) if json.nil?
      @tags[full_name.downcase] = json&.map { |tag| tag['name'] }
    end
  end

  def not_found(kind, name)
    @output.puts "  => #{kind} not found"
    @stats[:not_found] += 1
  end
end
