require 'json'
require 'net/http'
require 'uri'

#
# A minimal client for the GitHub REST API
#
# Set the GITHUB_API_TOKEN environment variable to get the much higher rate
# limit for authenticated requests.
#
class GithubApi
  ROOT_URL = 'https://api.github.com'
  USER_AGENT = 'arduinolibraries.info loader'
  MAX_REDIRECTS = 5

  class Error < StandardError; end

  attr_reader :request_count

  def initialize(token: ENV['GITHUB_API_TOKEN'], root_url: ROOT_URL)
    @token = token
    @root = URI(root_url)
    @request_count = 0
  end

  # Returns the parsed JSON response, or nil if GitHub returns 404 Not Found
  # Redirects (for example to a renamed repository) are followed
  def get(path, params = {})
    uri = @root.dup
    uri.path = path
    uri.query = URI.encode_www_form(params) unless params.empty?
    request(uri)
  end

  private

  def request(uri, redirects = 0)
    raise Error, "Too many redirects for #{uri}" if redirects > MAX_REDIRECTS

    req = Net::HTTP::Get.new(uri)
    req['Accept'] = 'application/vnd.github+json'
    req['User-Agent'] = USER_AGENT
    req['Authorization'] = "Bearer #{@token}" unless @token.nil? || @token.empty?
    @request_count += 1
    response = connection(uri).request(req)

    case response
    when Net::HTTPSuccess then JSON.parse(response.body)
    when Net::HTTPNotFound then nil
    when Net::HTTPRedirection then request(URI.join(uri, response['Location']), redirects + 1)
    else raise Error, error_message(uri, response)
    end
  end

  # Re-use the connection, as there are lots of requests to the same host
  def connection(uri)
    key = [uri.host, uri.port]
    if @http.nil? || @http_key != key
      @http.finish if @http&.started?
      @http = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https')
      @http_key = key
    end
    @http
  end

  def error_message(uri, response)
    message = begin
      JSON.parse(response.body)['message']
    rescue StandardError
      response.body.to_s[0, 200]
    end
    text = "GitHub API request for #{uri.request_uri} failed: #{response.code} #{message}"
    if response['X-RateLimit-Remaining'] == '0'
      text += " (the rate limit resets at #{Time.at(response['X-RateLimit-Reset'].to_i).utc})"
    end
    text
  end
end
