require 'semverly'

class Version < Sequel::Model
  many_to_one :library

  # Sort a list of version strings, newest first, using semantic versioning.
  # Strings that aren't valid semantic versions are put at the end.
  def self.newest_first(versions)
    versions.sort_by { |version| sort_key(version) }.reverse
  end

  def self.sort_key(version)
    semver = SemVer.parse(version)
    semver.nil? ? [0, version] : [1, semver, version]
  end

  def semver
    SemVer.parse(version)
  end

  def latest?
    position.zero?
  end

  def to_s
    version
  end
end

# Table: versions
# Columns:
#  id                | INTEGER      | PRIMARY KEY AUTOINCREMENT
#  library_id        | INTEGER      | NOT NULL
#  version           | varchar(255) | NOT NULL
#  position          | INTEGER      | NOT NULL
#  url               | TEXT         |
#  archive_file_name | varchar(255) |
#  size              | INTEGER      |
#  checksum          | varchar(255) |
# Indexes:
#  sqlite_autoindex_versions_1        | UNIQUE (library_id, version)
#  versions_library_id_position_index | (library_id, position)
# Foreign key constraints:
#  (library_id) REFERENCES libraries
