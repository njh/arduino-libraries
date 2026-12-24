require_relative '../lib/github_api'
require 'webrick'

RSpec.describe GithubApi do
  # A local web server standing in for api.github.com
  before(:all) do
    @requests = []
    @server = WEBrick::HTTPServer.new(
      BindAddress: '127.0.0.1', Port: 0,
      Logger: WEBrick::Log.new(File::NULL), AccessLog: []
    )
    @server.mount_proc('/') do |req, res|
      @requests << req
      res['Content-Type'] = 'application/json'
      case req.path
      when '/repos/adafruit/RTClib'
        res.body = JSON.generate('full_name' => 'adafruit/RTClib', 'query' => req.query_string)
      when '/repos/old/name'
        res.status = 301
        res['Location'] = '/repos/adafruit/RTClib'
      when '/loop'
        res.status = 302
        res['Location'] = '/loop'
      when '/rate_limited'
        res.status = 403
        res['X-RateLimit-Remaining'] = '0'
        res['X-RateLimit-Reset'] = '1700000000'
        res.body = JSON.generate('message' => 'API rate limit exceeded')
      when '/broken'
        res.status = 500
        res.body = 'Oops'
      else
        res.status = 404
        res.body = JSON.generate('message' => 'Not Found')
      end
    end
    @thread = Thread.new { @server.start }
  end

  after(:all) do
    @server.shutdown
    @thread.join
  end

  before { @requests.clear }

  let(:api) { GithubApi.new(token: 'secret', root_url: "http://127.0.0.1:#{@server.listeners.first.addr[1]}") }

  it 'returns the parsed JSON response' do
    expect(api.get('/repos/adafruit/RTClib')).to include('full_name' => 'adafruit/RTClib')
  end

  it 'sends the query parameters' do
    expect(api.get('/repos/adafruit/RTClib', per_page: 100)['query']).to eql('per_page=100')
  end

  it 'sends the token, a user agent and the GitHub JSON media type' do
    api.get('/repos/adafruit/RTClib')
    expect(@requests.last['Authorization']).to eql('Bearer secret')
    expect(@requests.last['User-Agent']).to eql('arduinolibraries.info loader')
    expect(@requests.last['Accept']).to eql('application/vnd.github+json')
  end

  it 'does not send an Authorization header without a token' do
    GithubApi.new(token: nil, root_url: "http://127.0.0.1:#{@server.listeners.first.addr[1]}").get('/repos/adafruit/RTClib')
    expect(@requests.last['Authorization']).to be_nil
  end

  it 'follows redirects, such as to a renamed repository' do
    expect(api.get('/repos/old/name')).to include('full_name' => 'adafruit/RTClib')
  end

  it 'gives up after too many redirects' do
    expect { api.get('/loop') }.to raise_error(GithubApi::Error, /Too many redirects/)
  end

  it 'returns nil if not found' do
    expect(api.get('/repos/missing/repo')).to be_nil
  end

  it 'raises an error with the message and when the rate limit resets' do
    expect { api.get('/rate_limited') }.to raise_error(
      GithubApi::Error,
      'GitHub API request for /rate_limited failed: 403 API rate limit exceeded ' \
      '(the rate limit resets at 2023-11-14 22:13:20 UTC)'
    )
  end

  it 'raises an error for other failures' do
    expect { api.get('/broken') }.to raise_error(GithubApi::Error, /500 Oops/)
  end

  it 'counts the requests made' do
    api.get('/repos/adafruit/RTClib')
    api.get('/repos/old/name')
    expect(api.request_count).to eql(3)
  end
end
