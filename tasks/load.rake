namespace :load do
  desc "Load the SPDX licence list into the database"
  task :licenses => ['db:migrate', 'spdx_licences.json'] do
    ruby 'bin/load-licenses.rb'
  end

  desc "Load the Arduino Library Index into the database"
  task :arduino_index => ['db:migrate', :licenses, 'library_index_raw.json', 'repos_extras.csv'] do
    ruby 'bin/load-arduino-index.rb'
  end
end
