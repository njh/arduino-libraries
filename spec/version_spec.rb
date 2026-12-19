RSpec.describe Version do
  describe '.newest_first' do
    it 'sorts by semantic version, not alphabetically' do
      expect(Version.newest_first(['0.9.9', '0.9.10', '0.10.0'])).to eql(['0.10.0', '0.9.10', '0.9.9'])
    end

    it 'puts pre-release versions before the release' do
      expect(Version.newest_first(['1.0.0', '1.0.0-beta', '0.9.0'])).to eql(['1.0.0', '1.0.0-beta', '0.9.0'])
    end

    it 'treats a two-part version as having a zero patch number' do
      expect(Version.newest_first(['1.1', '1.0.1'])).to eql(['1.1', '1.0.1'])
    end

    it 'puts versions that are not semantic versions last' do
      expect(Version.newest_first(['banana', '0.0.1', '2.0.0'])).to eql(['2.0.0', '0.0.1', 'banana'])
    end
  end

  describe '#semver' do
    it 'returns the parsed semantic version' do
      expect(Version.new(version: '1.2.3').semver).to eq(SemVer.new(1, 2, 3))
    end
  end

  describe '#latest?' do
    it 'returns true for the version at position 0' do
      expect(Version.new(position: 0)).to be_latest
    end

    it 'returns false for older versions' do
      expect(Version.new(position: 1)).not_to be_latest
    end
  end

  describe '#to_s' do
    it 'returns the version string' do
      expect(Version.new(version: '1.2.3').to_s).to eql('1.2.3')
    end
  end

  describe 'validation' do
    let(:library) { create_library }

    it 'requires the version to be unique for each library' do
      create_version(library, '1.0.0')
      expect { create_version(library, '1.0.0', position: 1) }.to raise_error(Sequel::ValidationFailed)
    end

    it 'allows the same version number in different libraries' do
      other = create_library(key: 'other', name: 'Other')
      create_version(library, '1.0.0')
      expect { create_version(other, '1.0.0') }.not_to raise_error
    end
  end
end
