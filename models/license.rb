class License < Sequel::Model
  one_to_many :libraries, order: :key

  def key
    spdx_id.keyize
  end

  def path
    "/licenses/#{key}"
  end

  def title
    spdx_id.tr('-', ' ')
  end

  def to_s
    spdx_id
  end
end

# Table: licenses
# Columns:
#  id         | INTEGER      | PRIMARY KEY AUTOINCREMENT
#  spdx_id    | varchar(255) | NOT NULL
#  name       | varchar(255) | NOT NULL
#  deprecated | boolean      | NOT NULL DEFAULT 0
# Indexes:
#  sqlite_autoindex_licenses_1 | UNIQUE (spdx_id)
