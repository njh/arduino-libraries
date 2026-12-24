RSpec.describe Library do
  let(:library) { create_library(key: 'rtclib', name: 'RTClib') }

  describe '#path' do
    it 'returns the path to the library page' do
      expect(library.path).to eql('/libraries/rtclib')
    end
  end

  describe '#to_s' do
    it 'returns the name of the library' do
      expect(library.to_s).to eql('RTClib')
    end
  end

  describe '#github_full_name' do
    it 'returns the owner and name of the GitHub repository' do
      library.update(github_owner: 'Adafruit', github_name: 'RTClib')
      expect(library.github_full_name).to eql('Adafruit/RTClib')
    end

    it 'returns nil if the repository is not known' do
      expect(Library.new.github_full_name).to be_nil
    end
  end

  describe '#github_url' do
    it 'returns the URL of the GitHub repository' do
      expect(library.github_url).to eql('https://github.com/adafruit/RTClib')
    end

    it 'returns nil if the repository is not known' do
      expect(Library.new.github_url).to be_nil
    end
  end

  describe 'GitHub owner and name' do
    it 'can be found ignoring case' do
      library
      expect(Library.first(github_owner: 'ADAFRUIT', github_name: 'rtclib')).to eql(library)
    end

    it 'can be shared by more than one library' do
      library
      expect { create_library(key: 'other', name: 'RTClib') }.not_to raise_error
    end
  end

  describe '#author' do
    it 'returns the author of the library' do
      expect(library.author.username).to eql('adafruit')
    end
  end

  describe '#category' do
    it 'returns the name of the category' do
      expect(library.category).to eql('Timing')
    end
  end

  describe '#license' do
    it 'returns nil if no licence is set' do
      expect(library.license).to be_nil
    end

    it 'returns the licence if one is set' do
      mit = License.create(spdx_id: 'MIT', name: 'MIT License')
      library.update(license_id: mit.id)
      expect(library.license.spdx_id).to eql('MIT')
    end
  end

  describe '#versions' do
    before do
      create_version(library, '1.0.0', position: 2)
      create_version(library, '2.0.0', position: 0)
      create_version(library, '1.1.0', position: 1)
    end

    it 'returns the versions newest first' do
      expect(library.versions.map(&:version)).to eql(['2.0.0', '1.1.0', '1.0.0'])
    end

    it 'deletes the versions when the library is deleted' do
      expect { library.destroy }.to change { Version.count }.from(3).to(0)
    end
  end

  describe '#latest_version' do
    it 'returns the version at position 0' do
      create_version(library, '1.0.0', position: 1)
      create_version(library, '1.1.0', position: 0)
      expect(library.latest_version.version).to eql('1.1.0')
    end

    it 'returns nil if there are no versions' do
      expect(library.latest_version).to be_nil
    end
  end

  describe '#recent_versions' do
    it 'returns the 10 newest versions, newest first' do
      11.downto(0) { |position| create_version(library, "1.#{11 - position}.0", position: position) }
      expect(library.recent_versions.map(&:version)).to eql(11.downto(2).map { |minor| "1.#{minor}.0" })
    end
  end

  describe '#license_name' do
    let(:mit) { License.create(spdx_id: 'MIT', name: 'MIT License') }

    it 'returns the licence from the index' do
      library.update(license_id: mit.id, github_license: 'GPL-3.0')
      expect(library.license_name).to eql('MIT')
    end

    it 'falls back to the licence detected by GitHub' do
      library.update(github_license: 'GPL-3.0')
      expect(library.license_name).to eql('GPL-3.0')
    end

    it 'returns nil if the licence is not known' do
      expect(library.license_name).to be_nil
    end
  end

  describe '#types' do
    it 'stores the list of types' do
      library.update(types: ['Official', 'Recommended'])
      expect(Library[library.id].types).to eql(['Official', 'Recommended'])
    end
  end

  describe '#architectures' do
    it 'stores the list of architectures exactly as given' do
      library.update(architectures: ['*', 'STM32F1', 'avr'])
      expect(Library[library.id].architectures).to eql(['*', 'STM32F1', 'avr'])
    end
  end

  describe '#architecture_names' do
    it 'returns the single-word architectures, in lower case, sorted and without duplicates' do
      library.update(architectures: ['*', 'samd', 'AVR', 'ArduinoCore-mbed', 'avr'])
      expect(library.architecture_names).to eql(['avr', 'samd'])
    end

    it 'returns an empty list if there are no architectures' do
      expect(Library.new.architecture_names).to eql([])
    end
  end

  describe 'dataset methods' do
    before do
      create_library(key: 'rtclib', category: 'Timing', types: ['Contributed'], architectures: ['*'])
      create_library(key: 'sd', category: 'Data Storage', types: ['Official', 'Recommended'],
                     architectures: ['AVR', 'samd', 'ArduinoCore-mbed'])
      create_library(key: 'servo', category: 'Device Control', types: ['Official'],
                     architectures: ['avr', 'sam'])
    end

    describe '.in_category' do
      it 'returns the libraries in a category' do
        expect(Library.in_category('Data Storage').select_map(:key)).to eql(['sd'])
      end
    end

    describe '.with_type' do
      it 'returns the libraries with a type' do
        expect(Library.with_type('Official').select_order_map(:key)).to eql(['sd', 'servo'])
      end

      it 'matches the type exactly' do
        expect(Library.with_type('official').count).to eql(0)
      end
    end

    describe '.with_architecture' do
      it 'returns the libraries with an architecture, ignoring case' do
        expect(Library.with_architecture('avr').select_order_map(:key)).to eql(['sd', 'servo'])
        expect(Library.with_architecture('SAMD').select_order_map(:key)).to eql(['sd'])
      end

      it 'does not match the wildcard architecture' do
        expect(Library.with_architecture('esp32').count).to eql(0)
      end
    end

    describe 'licences' do
      before do
        mit = License.create(spdx_id: 'MIT', name: 'MIT License')
        Library.first(key: 'rtclib').update(license_id: mit.id, github_license: 'GPL-3.0')
        Library.first(key: 'sd').update(github_license: 'MIT')
      end

      it '.with_license uses the index, or else the licence detected by GitHub' do
        expect(Library.with_license('MIT').select_order_map(:key)).to eql(['rtclib', 'sd'])
        expect(Library.with_license('GPL-3.0').count).to eql(0)
      end

      it '.license_names returns the sorted list of licences in use' do
        Library.first(key: 'servo').update(github_license: 'Apache-2.0')
        expect(Library.license_names).to eql(['Apache-2.0', 'MIT'])
      end

      it '.license_names leaves out licences that cannot have their own page' do
        Library.first(key: 'servo').update(github_license: 'GPL-3.0+')
        expect(Library.license_names).to eql(['MIT'])
      end
    end

    describe '.most_recent' do
      it 'sorts by the release date of the newest version, leaving out libraries without one' do
        { 'rtclib' => Time.utc(2023, 5, 1), 'sd' => Time.utc(2024, 1, 1), 'servo' => nil }.each do |key, time|
          library = Library.first(key: key)
          create_version(library, '2.0.0', position: 0, released_at: time)
          create_version(library, '1.0.0', position: 1, released_at: Time.utc(2025, 1, 1))
        end
        expect(Library.most_recent.map(&:key)).to eql(['sd', 'rtclib'])
      end
    end

    describe '.most_starred and .most_forked' do
      it 'sort with the most first, leaving out libraries that have not been fetched' do
        Library.first(key: 'rtclib').update(stargazers_count: 5, forks_count: 30)
        Library.first(key: 'servo').update(stargazers_count: 20, forks_count: 4)
        expect(Library.most_starred.map(&:key)).to eql(['servo', 'rtclib'])
        expect(Library.most_forked.map(&:key)).to eql(['rtclib', 'servo'])
      end
    end

    describe '.category_names' do
      it 'returns the sorted list of categories in use' do
        expect(Library.category_names).to eql(['Data Storage', 'Device Control', 'Timing'])
      end

      it 'can be filtered' do
        expect(Library.with_type('Official').category_names).to eql(['Data Storage', 'Device Control'])
      end
    end

    describe '.type_names' do
      it 'returns the sorted list of types in use' do
        expect(Library.type_names).to eql(['Contributed', 'Official', 'Recommended'])
      end

      it 'can be filtered' do
        expect(Library.in_category('Device Control').type_names).to eql(['Official'])
      end
    end

    describe '.architecture_names' do
      it 'returns the sorted list of single-word architectures in use, in lower case' do
        expect(Library.architecture_names).to eql(['avr', 'sam', 'samd'])
      end

      it 'can be filtered' do
        expect(Library.in_category('Device Control').architecture_names).to eql(['avr', 'sam'])
      end
    end
  end

  describe 'validation' do
    it 'requires a key' do
      expect { create_library(key: nil) }.to raise_error(Sequel::ValidationFailed, /key is not present/)
    end

    it 'requires a unique key' do
      library
      expect { create_library(key: 'rtclib') }.to raise_error(Sequel::ValidationFailed, /key is already taken/)
    end

    it 'requires a category' do
      expect { create_library(category: nil) }.to raise_error(Sequel::ValidationFailed, /category is not present/)
    end

    it 'requires the types and architectures' do
      expect { create_library(types: nil, architectures: nil) }.to raise_error(
        Sequel::ValidationFailed, /types is not present, architectures is not present/
      )
    end

    it 'requires an author' do
      expect { create_library(author_id: nil) }.to raise_error(Sequel::ValidationFailed, /author_id is not present/)
    end

    it 'requires the GitHub owner and name' do
      expect { create_library(github_owner: nil, github_name: nil) }.to raise_error(
        Sequel::ValidationFailed, /github_owner is not present, github_name is not present/
      )
    end
  end
end
