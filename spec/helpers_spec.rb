RSpec.describe 'helpers' do
  describe '#link_to' do
    it 'links to the :href given' do
      expect(link_to('SD', :href => '/libraries/sd')).to eql("<a href='/libraries/sd'>SD</a>")
    end

    it 'links to the text if there is no :href' do
      expect(link_to('https://github.com/njh')).to eql("<a href='https://github.com/njh'>https://github.com/njh</a>")
    end
  end
end
