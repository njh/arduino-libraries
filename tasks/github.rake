desc "Download information about repos from Github"
file 'github_repos.json' => 'library_index_clean.json' do |task|
  ruby 'bin/fetch-github-repos.rb'
end

desc "Download information about version tags from Github"
file 'github_commits.json' => 'library_index_clean.json' do |task|
  ruby 'bin/fetch-github-commits.rb'
end

desc "Download information about users from Github"
file 'github_users.json' => 'library_index_clean.json' do |task|
  ruby 'bin/fetch-github-users.rb'
end
