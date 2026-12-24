class Author < Sequel::Model
  one_to_many :libraries, order: :key

  def before_validation
    self.username = username.downcase unless username.nil?
    super
  end

  def path
    "/authors/#{username}"
  end

  def github_url
    "https://github.com/#{username}"
  end

  # The name on their GitHub profile, or else the author name from their library
  def to_s
    profile_name || name || username
  end
end

# Table: authors
# Columns:
#  id                | INTEGER      | PRIMARY KEY AUTOINCREMENT
#  username          | varchar(255) | NOT NULL
#  name              | varchar(255) |
#  profile_name      | varchar(255) |
#  homepage          | TEXT         |
#  location          | varchar(255) |
#  company           | varchar(255) |
#  github_fetched_at | timestamp    |
# Indexes:
#  sqlite_autoindex_authors_1 | UNIQUE (username)
