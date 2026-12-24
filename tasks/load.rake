namespace :load do
  desc "Load the SPDX licence list into the database"
  task :licenses => ['db:migrate', 'spdx_licences.json'] do
    ruby 'bin/load-licenses.rb'
  end

  desc "Load the Arduino Library Index into the database"
  task :arduino_index => ['db:migrate', :licenses, 'library_index_raw.json', 'repos_extras.csv'] do
    ruby 'bin/load-arduino-index.rb'
  end

  desc "Load data about repositories, users and releases from the GitHub API into the database"
  task :github => :arduino_index do
    ruby 'bin/load-github.rb'
  end

  namespace :github do
    %w[repos users releases].each do |step|
      desc "Load data about #{step} from the GitHub API into the database"
      task step => 'load:arduino_index' do
        ruby 'bin/load-github.rb', step
      end
    end
  end
end
