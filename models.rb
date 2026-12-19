require_relative 'db'
require_relative 'lib/helpers'
require 'sequel/model'
require 'json'

Sequel::Model.plugin :auto_validations
Sequel::Model.plugin :prepared_statements
Sequel::Model.plugin :update_or_create

Dir[File.join(__dir__, 'models', '*.rb')].sort.each { |file| require file }
