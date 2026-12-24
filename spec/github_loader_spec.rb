require_relative '../lib/github_loader'
require 'stringio'

RSpec.describe GithubLoader do
  let(:output) { StringIO.new }
  let(:responses) { {} }
  let(:api) { FakeGithubApi.new(responses) }
  let(:loader) { GithubLoader.new(api, output: output) }
  let(:author) { create_author(username: 'adafruit') }
  let!(:library) { create_library(key: 'rtclib', name: 'RTClib', author: author) }

  describe '#load_repos' do
    let(:responses) do
      {
        '/repos/adafruit/RTClib' => {
          'full_name' => 'adafruit/RTClib', 'stargazers_count' => 600, 'forks_count' => 700,
          'license' => { 'key' => 'mit', 'spdx_id' => 'MIT' }
        }
      }
    end

    it 'stores the star and fork counts and the licence' do
      loader.load_repos
      expect(library.reload.values).to include(stargazers_count: 600, forks_count: 700, github_license: 'MIT')
      expect(library.github_fetched_at).to be_within(5).of(Time.now)
    end

    it 'only fetches a repository shared by two libraries once' do
      other = create_library(key: 'rtclib-extra', name: 'RTClib', author: author)
      loader.load_repos
      expect(api.requests).to eql(['/repos/adafruit/RTClib'])
      expect(other.reload.stargazers_count).to eql(600)
    end

    it 'does not fetch a repository again' do
      loader.load_repos
      loader2 = GithubLoader.new(api, output: output)
      loader2.load_repos
      expect(api.requests.size).to eql(1)
      expect(loader2.stats[:repos]).to eql(0)
    end

    it 'stores a repository that was not found as fetched, without any data' do
      library.update(github_name: 'Missing')
      loader.load_repos
      expect(library.reload.values).to include(stargazers_count: nil, forks_count: nil, github_license: nil)
      expect(library.github_fetched_at).not_to be_nil
      expect(output.string).to include("Fetching repository: adafruit/Missing\n  => repository not found")
    end

    it 'keeps what was fetched before an error' do
      broken = create_library(key: 'zzz', name: 'ZZZ', author: author)
      responses['/repos/adafruit/ZZZ'] = :error
      expect { loader.load_repos }.to raise_error(GithubApi::Error)
      expect(library.reload.stargazers_count).to eql(600)
      expect(broken.reload.github_fetched_at).to be_nil
    end
  end

  describe '#load_users' do
    let(:responses) do
      {
        '/users/adafruit' => {
          'login' => 'adafruit', 'name' => ' Adafruit Industries ', 'blog' => 'adafruit.com',
          'location' => 'New York, NY', 'company' => 'Adafruit'
        }
      }
    end

    it "stores the name, homepage, location and company from the user's profile" do
      loader.load_users
      expect(author.reload.values).to include(
        profile_name: 'Adafruit Industries', homepage: 'http://adafruit.com/',
        location: 'New York, NY', company: 'Adafruit'
      )
      expect(author.to_s).to eql('Adafruit Industries')
    end

    it 'ignores a blank profile name, or one that is the same as the username' do
      responses['/users/adafruit'].merge!('name' => 'adafruit', 'blog' => '')
      loader.load_users
      expect(author.reload.profile_name).to be_nil
      expect(author.homepage).to be_nil
    end

    it 'stores a user that was not found as fetched, without any data' do
      responses.clear
      loader.load_users
      expect(author.reload.values).to include(profile_name: nil, homepage: nil)
      expect(author.github_fetched_at).not_to be_nil
    end

    it 'does not fetch a user again' do
      loader.load_users
      loader.load_users
      expect(api.requests).to eql(['/users/adafruit'])
    end
  end

  describe '#load_releases' do
    let(:tags) { %w[v1.2 1.1.0 release-1.0.0] }
    let(:responses) do
      {
        '/repos/adafruit/RTClib/tags' => tags.map { |name| { 'name' => name } },
        '/repos/adafruit/RTClib/commits/v1.2' => {
          'sha' => 'abc123', 'commit' => { 'committer' => { 'date' => '2023-01-02T03:04:05Z' } }
        },
        '/repos/adafruit/RTClib/commits/1.1.0' => {
          'sha' => 'def456', 'commit' => { 'committer' => { 'date' => '2022-06-07T08:09:10Z' } }
        }
      }
    end

    before do
      create_version(library, '1.2.0', position: 0)
      create_version(library, '1.1.0', position: 1)
      create_version(library, '1.0.0', position: 2)
    end

    def version(number)
      Version.first(library_id: library.id, version: number)
    end

    it 'stores the tag, commit and commit date for each version' do
      loader.load_releases
      expect(version('1.1.0').values).to include(git_tag: '1.1.0', git_sha: 'def456', released_at: Time.utc(2022, 6, 7, 8, 9, 10))
      expect(version('1.1.0').github_url).to eql('https://github.com/adafruit/RTClib/commits/1.1.0')
    end

    it "matches a tag with a 'v' prefix and without '.0' on the end" do
      loader.load_releases
      expect(version('1.2.0').values).to include(git_tag: 'v1.2', git_sha: 'abc123', released_at: Time.utc(2023, 1, 2, 3, 4, 5))
    end

    it 'stores versions without a matching tag as fetched, without a tag' do
      loader.load_releases
      expect(version('1.0.0').values).to include(git_tag: nil, git_sha: nil, released_at: nil)
      expect(version('1.0.0').github_fetched_at).not_to be_nil
      expect(loader.stats).to include(releases: 2, tags_not_found: 1)
    end

    it 'fetches the list of tags once for each repository, 100 at a time' do
      loader.load_releases
      expect(api.requests).to eql([
        '/repos/adafruit/RTClib/tags?per_page=100',
        '/repos/adafruit/RTClib/commits/v1.2',
        '/repos/adafruit/RTClib/commits/1.1.0'
      ])
    end

    it 'does not look up versions again' do
      loader.load_releases
      GithubLoader.new(api, output: output).load_releases
      expect(api.requests.size).to eql(3)
    end

    it 'only looks up the newest versions of each library' do
      Version.where(library_id: library.id).update(position: Sequel[:position] + 8)
      loader.load_releases
      expect(version('1.2.0').github_fetched_at).not_to be_nil
      expect(version('1.1.0').github_fetched_at).not_to be_nil
      expect(version('1.0.0').github_fetched_at).to be_nil
    end

    it 'stores the versions as fetched, without tags, if the repository was not found' do
      responses.clear
      loader.load_releases
      expect(Version.exclude(github_fetched_at: nil).count).to eql(3)
      expect(Version.exclude(git_tag: nil).count).to eql(0)
    end
  end

  describe '.find_tag' do
    it 'returns the first tag that matches, in the order given' do
      expect(GithubLoader.find_tag(%w[1.2 v1.2.0], '1.2.0')).to eql('1.2')
    end

    it 'ignores case and allows an underscore prefix' do
      expect(GithubLoader.find_tag(%w[V_2.0.1], '2.0.1')).to eql('V_2.0.1')
    end

    it 'does not treat dots in the version as wildcards' do
      expect(GithubLoader.find_tag(%w[1x2x3], '1.2.3')).to be_nil
    end
  end

  describe '#print_summary' do
    it 'reports what was fetched and the number of API requests' do
      loader.load_users
      loader.print_summary
      expect(output.string).to include(
        'GitHub: fetched 0 repositories, 1 users and 0 releases (0 without a matching tag), using 1 API requests'
      )
    end
  end
end
