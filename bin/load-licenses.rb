#!/usr/bin/env ruby
#
# Load the SPDX licence list into the database
#

require 'bundler/setup'
require 'json'
require_relative '../models'

data = JSON.parse(File.read('spdx_licences.json', encoding: 'UTF-8'))

DB.transaction do
  data['licenses'].each do |entry|
    License.update_or_create(spdx_id: entry['licenseId']) do |license|
      license.name = entry['name']
      license.deprecated = entry['isDeprecatedLicenseId']
    end
  end
end

puts "Licences: #{License.count} (SPDX licence list version #{data['licenseListVersion']})"
