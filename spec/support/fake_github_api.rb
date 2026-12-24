require_relative '../../lib/github_api'

# Stands in for GithubApi in specs
# responses: a hash of path => parsed JSON; unknown paths are 404 Not Found (nil)
# A response of :error raises a GithubApi::Error, like hitting the rate limit
class FakeGithubApi
  attr_reader :requests

  def initialize(responses = {})
    @responses = responses
    @requests = []
  end

  def get(path, params = {})
    @requests << (params.empty? ? path : "#{path}?#{URI.encode_www_form(params)}")
    response = @responses[path]
    raise GithubApi::Error, "Failed: #{path}" if response == :error

    response
  end

  def request_count
    @requests.size
  end
end
