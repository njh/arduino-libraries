require 'sequel/core'

DB = Sequel.connect(
  ENV.fetch('DATABASE_URL') { "sqlite://#{File.join(__dir__, 'database.sqlite')}" }
)

if ENV['SQL_LOG']
  require 'logger'
  DB.loggers << Logger.new($stdout)
end
