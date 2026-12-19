namespace :db do
  desc "Migrate database to latest version"
  task :migrate do
    require_relative '../db'
    Sequel.extension :migration
    unless Sequel::Migrator.is_current?(DB, 'migrate')
      require 'logger'
      DB.loggers << Logger.new($stdout) if DB.loggers.empty?
      Sequel::Migrator.run(DB, 'migrate')
    end
  end

  desc "Annotate Sequel models with the database schema"
  task :annotate => :migrate do
    require_relative '../models'
    require 'sequel/annotate'
    Sequel::Annotate.annotate(Dir['models/*.rb'])
  end
end
