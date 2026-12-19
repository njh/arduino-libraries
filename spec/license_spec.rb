RSpec.describe License do
  let(:license) { License.create(spdx_id: 'LGPL-2.1', name: 'GNU Lesser General Public License v2.1 only') }

  describe '#key' do
    it 'derives a URL key from the SPDX identifier' do
      expect(license.key).to eql('lgpl-2-1')
    end
  end

  describe '#path' do
    it 'returns the path to the licence page' do
      expect(license.path).to eql('/licenses/lgpl-2-1')
    end
  end

  describe '#title' do
    it 'replaces dashes with spaces' do
      expect(license.title).to eql('LGPL 2.1')
    end
  end

  describe '#to_s' do
    it 'returns the SPDX identifier' do
      expect(license.to_s).to eql('LGPL-2.1')
    end
  end

  describe '#deprecated' do
    it 'defaults to false' do
      expect(license.deprecated).to be(false)
    end
  end

  describe 'SPDX identifier' do
    it 'can be found ignoring case' do
      license
      expect(License.find(spdx_id: 'lgpl-2.1')).to eql(license)
    end
  end

  describe '#libraries' do
    it 'returns the libraries with this licence' do
      create_library(license_id: license.id)
      expect(license.libraries.map(&:key)).to eql(['rtclib'])
    end
  end
end
