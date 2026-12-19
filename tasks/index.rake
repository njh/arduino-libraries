desc "Create the clean index JSON file"
file 'library_index_clean.json' => ['library_index_raw.json', 'repos_extras.csv', 'spdx_licences.json'] do |task|
  ruby 'bin/build-clean-index.rb'
end

desc "Create the index JSON file with added Github info"
file 'library_index_with_github.json' => ['library_index_clean.json', 'github_repos.json', 'github_commits.json', 'github_users.json'] do |task|
  ruby 'bin/build-index-with-github.rb'
end
