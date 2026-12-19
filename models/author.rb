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

  def to_s
    name || username
  end
end

# Table: authors
# Columns:
#  id       | INTEGER      | PRIMARY KEY AUTOINCREMENT
#  username | varchar(255) | NOT NULL
#  name     | varchar(255) |
# Indexes:
#  sqlite_autoindex_authors_1 | UNIQUE (username)
