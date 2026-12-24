RSpec.describe Author do
  let(:author) { create_author(username: 'adafruit', name: 'Adafruit Industries') }

  describe '#username' do
    it 'is converted to lower case' do
      expect(create_author(username: 'SparkFun').username).to eql('sparkfun')
    end

    it 'is unique, ignoring case' do
      author
      expect { Author.create(username: 'Adafruit') }.to raise_error(Sequel::ValidationFailed)
    end

    it 'can be found ignoring case' do
      author
      expect(Author.find(username: 'AdaFruit')).to eql(author)
    end
  end

  describe '#path' do
    it 'returns the path to the author page' do
      expect(author.path).to eql('/authors/adafruit')
    end
  end

  describe '#github_url' do
    it 'returns the URL of the GitHub profile' do
      expect(author.github_url).to eql('https://github.com/adafruit')
    end
  end

  describe '#to_s' do
    it 'returns the name' do
      expect(author.to_s).to eql('Adafruit Industries')
    end

    it 'prefers the name on their GitHub profile' do
      author.update(profile_name: 'Adafruit')
      expect(author.to_s).to eql('Adafruit')
    end

    it 'falls back to the username if there is no name' do
      expect(Author.new(username: 'njh').to_s).to eql('njh')
    end
  end

  describe '#libraries' do
    it 'returns the libraries by the author, sorted by key' do
      create_library(key: 'rtclib', name: 'RTClib', author: author)
      create_library(key: 'adafruit-gfx-library', name: 'Adafruit GFX Library', author: author)
      create_library(key: 'other', name: 'Other', author: create_author(username: 'njh'))

      expect(author.libraries.map(&:key)).to eql(['adafruit-gfx-library', 'rtclib'])
    end
  end
end
