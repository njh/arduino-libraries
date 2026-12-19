#!/usr/bin/env ruby
#
# Load the Arduino Library Manager index into the database
#

require 'bundler/setup'
require_relative '../models'
require_relative '../lib/arduino_index_loader'

ArduinoIndexLoader.load_files('library_index_raw.json', 'repos_extras.csv')
