require_relative '../lib/arduino_index_loader'
require 'stringio'

RSpec.describe ArduinoIndexLoader do
  let(:output) { StringIO.new }
  let(:repos_extras) { [] }

  # Build an entry in the same format as library_index.json
  def entry(name, version, **attrs)
    slug = name.gsub(/\W+/, '_')
    {
      'name' => name,
      'version' => version,
      'author' => 'Adafruit',
      'maintainer' => 'Adafruit <info@adafruit.com>',
      'sentence' => "A library called #{name}",
      'paragraph' => 'More details.',
      'website' => "https://github.com/adafruit/#{slug}",
      'category' => 'Timing',
      'architectures' => ['*'],
      'types' => ['Contributed'],
      'repository' => "https://github.com/adafruit/#{slug}.git",
      'url' => "https://downloads.arduino.cc/libraries/github.com/adafruit/#{slug}-#{version}.zip",
      'archiveFileName' => "#{slug}-#{version}.zip",
      'size' => 1234,
      'checksum' => 'SHA-256:abcd'
    }.merge(attrs.transform_keys(&:to_s))
  end

  def load(entries)
    loader = ArduinoIndexLoader.new(entries, repos_extras, output: output)
    loader.run
    loader
  end

  before do
    License.create(spdx_id: 'MIT', name: 'MIT License')
  end

  describe 'grouping entries into libraries' do
    it 'creates one library for each library name' do
      load([entry('RTClib', '1.0.0'), entry('RTClib', '1.1.0'), entry('SD', '1.0.0')])
      expect(Library.select_order_map(:key)).to eql(['rt-clib', 'sd'])
    end

    it 'merges names that have the same key' do
      load([entry('Foo Bar', '1.0.0'), entry('FooBar', '2.0.0')])
      library = Library.first(key: 'foo-bar')
      expect(library.versions.map(&:version)).to eql(['2.0.0', '1.0.0'])
      expect(library.name).to eql('FooBar')
    end

    it 'ignores entries without a name' do
      load([entry('', '1.0.0')])
      expect(Library.count).to eql(0)
    end
  end

  describe 'library metadata' do
    let(:library) { Library.first(key: 'rt-clib') }

    before do
      load([
        entry('RTClib', '1.10.0',
              sentence: 'Old sentence', category: 'Other', types: ['Arduino']),
        entry('RTClib', '1.2.0',
              author: 'Old Author', sentence: 'Old sentence'),
        entry('RTClib', '2.0.0-beta',
              author: 'JeeLabs <jc@wippler.nl>, Adafruit',
              maintainer: 'Adafruit <info@adafruit.com>',
              sentence: 'A <b>fork</b> of Jeelab&apos;s RTC library',
              paragraph: 'Works with <i>DS1307</i>',
              website: 'github.com/adafruit/RTClib',
              category: 'Timing',
              architectures: ['*', 'AVR', 'samd', 'ArduinoCore-mbed', 'avr'],
              types: ['Arduino', 'Recommended'],
              license: 'MIT')
      ])
    end

    it 'takes the metadata from the newest version' do
      expect(library.name).to eql('RTClib')
      expect(library.category).to eql('Timing')
    end

    it 'removes email addresses from the author and maintainer' do
      expect(library.author_name).to eql('JeeLabs, Adafruit')
      expect(library.maintainer_name).to eql('Adafruit')
    end

    it 'removes HTML from the sentence' do
      expect(library.sentence).to eql("A fork of Jeelab's RTC library")
    end

    it 'leaves the paragraph unchanged' do
      expect(library.paragraph).to eql('Works with <i>DS1307</i>')
    end

    it 'cleans up the website URL, using https for GitHub' do
      expect(library.website).to eql('https://github.com/adafruit/RTClib')
    end

    it 'stores the repository URL as given' do
      expect(library.repository_url).to eql('https://github.com/adafruit/RTClib.git')
    end

    it 'renames the Arduino type to Official' do
      expect(library.types).to eql(['Official', 'Recommended'])
    end

    it 'stores the architectures exactly as given' do
      expect(library.architectures).to eql(['*', 'AVR', 'samd', 'ArduinoCore-mbed', 'avr'])
    end

    it 'normalises the single-word architecture names' do
      expect(library.architecture_names).to eql(['avr', 'samd'])
    end

    it 'links the licence' do
      expect(library.license.spdx_id).to eql('MIT')
    end

    it 'only uses the categories of the newest versions' do
      expect(Library.category_names).to eql(['Timing'])
    end

    it 'uses a default category if none is given' do
      load([entry('SD', '1.0.0', category: ' ')])
      expect(Library.first(key: 'sd').category).to eql('Uncategorized')
    end

    it 'removes duplicate types' do
      load([entry('SD', '1.0.0', types: ['Arduino', 'Official'])])
      expect(Library.first(key: 'sd').types).to eql(['Official'])
    end
  end

  describe 'versions' do
    let(:library) { Library.first(key: 'rt-clib') }

    before do
      load([
        entry('RTClib', '1.2.0'),
        entry('RTClib', '1.10.0', size: 5678, checksum: 'SHA-256:ef01'),
        entry('RTClib', '1.9.0')
      ])
    end

    it 'stores the versions, newest first' do
      expect(library.versions.map(&:version)).to eql(['1.10.0', '1.9.0', '1.2.0'])
      expect(library.versions.map(&:position)).to eql([0, 1, 2])
    end

    it 'stores the download details for each version' do
      expect(library.latest_version.values).to include(
        version: '1.10.0',
        url: 'https://downloads.arduino.cc/libraries/github.com/adafruit/RTClib-1.10.0.zip',
        archive_file_name: 'RTClib-1.10.0.zip',
        size: 5678,
        checksum: 'SHA-256:ef01'
      )
    end

    it 'only stores one copy of a version that appears twice' do
      load([entry('RTClib', '1.0.0', size: 1), entry('RTClib', '1.0.0', size: 2)])
      expect(library.versions.map { |v| [v.version, v.size] }).to eql([['1.0.0', 2]])
    end
  end

  describe 'licences' do
    it 'matches the SPDX identifier ignoring case' do
      load([entry('RTClib', '1.0.0', license: 'mit')])
      expect(Library.first.license.spdx_id).to eql('MIT')
    end

    it 'ignores licences that are not in the SPDX list, and reports them' do
      loader = load([entry('RTClib', '1.0.0', license: 'GPLv3'), entry('SD', '1.0.0', license: 'GPLv3')])
      expect(Library.exclude(license_id: nil).count).to eql(0)
      expect(loader.invalid_licenses).to eql('GPLv3' => 2)
      expect(output.string).to include('Ignored 1 invalid licences: GPLv3 (2)')
    end

    it 'ignores blank licences' do
      loader = load([entry('RTClib', '1.0.0', license: ' ')])
      expect(Library.first.license).to be_nil
      expect(loader.invalid_licenses).to be_empty
    end
  end

  describe 'GitHub repository and author' do
    it 'stores the GitHub owner and repository name using the case given' do
      load([entry('RTClib', '1.0.0', repository: 'https://github.com/Adafruit/RTClib.git', website: '')])
      expect(Library.first.github_full_name).to eql('Adafruit/RTClib')
    end

    it 'creates the author with a lower case username, named after the library author' do
      load([entry('RTClib', '1.0.0', repository: 'https://github.com/Adafruit/RTClib', author: 'Adafruit <x@y.com>')])
      author = Library.first.author
      expect(author.username).to eql('adafruit')
      expect(author.name).to eql('Adafruit')
    end

    context 'when an author has libraries with different author names' do
      let(:entries) do
        [
          entry('Foo', '1.0.0', author: 'First Name', repository: 'https://github.com/njh/foo.git', website: ''),
          entry('Bar', '1.0.0', author: 'Last Name', repository: 'https://github.com/njh/bar.git', website: '')
        ]
      end

      it 'uses the author name of the last library in the index' do
        load(entries)
        expect(Author.first.name).to eql('Last Name')
      end

      it 'does not update the author when loaded again' do
        load(entries)
        expect(load(entries).stats[:authors_updated]).to eql(0)
      end
    end

    it 'prefers the repository name from the website, if it is on GitHub with the same owner' do
      load([entry('RTClib', '1.0.0',
                  repository: 'https://github.com/adafruit/RTClib-old.git',
                  website: 'https://github.com/adafruit/RTClib')])
      expect(Library.first.github_full_name).to eql('adafruit/RTClib')
    end

    it 'ignores the website if it is owned by someone else' do
      load([entry('RTClib', '1.0.0',
                  repository: 'https://github.com/adafruit/RTClib.git',
                  website: 'https://github.com/someone/else')])
      expect(Library.first.github_full_name).to eql('adafruit/RTClib')
    end

    it 'allows more than one library in the same repository' do
      load([
        entry('Foo', '1.0.0', repository: 'https://github.com/njh/libs.git', website: ''),
        entry('Bar', '1.0.0', repository: 'https://github.com/njh/libs.git', website: '')
      ])
      expect(Library.order(:key).map(&:github_full_name)).to eql(['njh/libs', 'njh/libs'])
      expect(Author.first.libraries.map(&:key)).to eql(['bar', 'foo'])
    end

    context 'with an override in repos_extras.csv' do
      let(:repos_extras) do
        [{ 'key' => 'rt-clib', 'type' => 'github', 'username' => 'NewOwner', 'reponame' => 'NewName' }]
      end

      it 'uses the username and repository name from the override' do
        load([entry('RTClib', '1.0.0')])
        expect(Library.first.github_full_name).to eql('NewOwner/NewName')
        expect(Library.first.author.username).to eql('newowner')
      end
    end

    context 'with a library disabled in repos_extras.csv' do
      let(:repos_extras) do
        [
          { 'key' => 'rt-clib', 'type' => 'github', 'username' => 'adafruit', 'reponame' => 'RTClib' },
          { 'key' => 'rt-clib', 'type' => 'disabled', 'username' => nil, 'reponame' => nil }
        ]
      end

      it 'skips the library' do
        loader = load([entry('RTClib', '1.0.0'), entry('SD', '1.0.0')])
        expect(Library.select_map(:key)).to eql(['sd'])
        expect(loader.stats[:disabled]).to eql(1)
      end
    end

    it 'skips libraries that are not on GitHub' do
      loader = load([
        entry('Foo', '1.0.0', repository: 'https://bitbucket.org/njh/foo.git'),
        entry('Bar', '1.0.0', repository: 'https://gitlab.com/njh/bar.git'),
        entry('Baz', '1.0.0', repository: 'https://example.com/baz.git')
      ])
      expect(Library.count).to eql(0)
      expect(loader.stats[:not_github]).to eql(3)
      expect(output.string).to include('Ignoring BitBucket project: Foo')
      expect(output.string).to include('Ignoring GitLab project: Bar')
      expect(output.string).to include("Ignoring project that isn't on GitHub: Baz")
    end
  end

  describe 'loading again' do
    let(:entries) { [entry('RTClib', '1.0.0'), entry('RTClib', '1.1.0'), entry('SD', '1.0.0')] }

    before { load(entries) }

    it 'does not change anything if the index is the same' do
      loader = load(entries)
      expect(loader.stats.values.sum).to eql(0)
    end

    it 'adds new versions and re-orders the existing ones' do
      load(entries + [entry('RTClib', '1.2.0')])
      library = Library.first(key: 'rt-clib')
      expect(library.versions.map(&:version)).to eql(['1.2.0', '1.1.0', '1.0.0'])
      expect(library.latest_version.version).to eql('1.2.0')
    end

    it 'deletes versions that are no longer in the index' do
      loader = load([entry('RTClib', '1.1.0'), entry('SD', '1.0.0')])
      expect(Library.first(key: 'rt-clib').versions.map(&:version)).to eql(['1.1.0'])
      expect(loader.stats[:versions_deleted]).to eql(1)
    end

    it 'updates changed metadata' do
      load([entry('RTClib', '1.0.0'), entry('RTClib', '1.1.0', sentence: 'New'), entry('SD', '1.0.0')])
      expect(Library.first(key: 'rt-clib').sentence).to eql('New')
    end

    it 'updates types and architectures' do
      load([
        entry('RTClib', '1.0.0'),
        entry('RTClib', '1.1.0', types: ['Recommended'], architectures: ['esp32']),
        entry('SD', '1.0.0')
      ])
      library = Library.first(key: 'rt-clib')
      expect(library.types).to eql(['Recommended'])
      expect(library.architectures).to eql(['esp32'])
    end

    describe 'data fetched from GitHub' do
      let(:fetched_at) { Time.utc(2024, 1, 10) }

      before do
        Library.dataset.update(stargazers_count: 5, github_license: 'MIT', github_fetched_at: fetched_at)
        Version.dataset.update(git_tag: 'v1', git_sha: 'abc', github_fetched_at: fetched_at)
      end

      it 'is kept when the repository is the same' do
        load(entries)
        expect(Library.first(key: 'rt-clib').values).to include(stargazers_count: 5, github_fetched_at: fetched_at)
        expect(Version.exclude(git_tag: 'v1').count).to eql(0)
      end

      it 'is cleared when the repository changes, so it is fetched again' do
        moved = entries.map { |e| e['name'] == 'RTClib' ? e.merge('repository' => 'https://github.com/neworg/RTClib.git', 'website' => '') : e }
        load(moved)
        library = Library.first(key: 'rt-clib')
        expect(library.values).to include(github_owner: 'neworg', stargazers_count: nil, github_license: nil, github_fetched_at: nil)
        expect(library.versions.map(&:git_tag)).to eql([nil, nil])
        expect(Library.first(key: 'sd').stargazers_count).to eql(5)
      end
    end

    describe 'when a library is removed from the index' do
      let!(:loader) do
        load([entry('SD', '1.0.0', category: 'Data Storage', types: ['Arduino'],
                    architectures: ['avr'], repository: 'https://github.com/arduino-libraries/SD.git',
                    website: '')])
      end

      it 'deletes the library and its versions' do
        expect(Library.select_map(:key)).to eql(['sd'])
        expect(Version.count).to eql(1)
        expect(loader.stats[:libraries_deleted]).to eql(1)
      end

      it 'deletes authors that no longer have libraries' do
        expect(Author.select_map(:username)).to eql(['arduino-libraries'])
      end

      it 'no longer lists the categories, types and architectures it used' do
        expect(Library.category_names).to eql(['Data Storage'])
        expect(Library.type_names).to eql(['Official'])
        expect(Library.architecture_names).to eql(['avr'])
      end
    end
  end

  describe '.load_files' do
    it 'loads the index and repos extras from files' do
      loader = ArduinoIndexLoader.load_files(
        File.join(FIXTURES_DIR, 'library_index.json'),
        File.join(FIXTURES_DIR, 'repos_extras.csv'),
        output: output
      )
      expect(Library.select_order_map(:key)).to eql(['rt-clib'])
      expect(Library.first.author_name).to eql('Jürgen Müller')
      expect(loader.stats[:disabled]).to eql(1)
    end
  end
end
