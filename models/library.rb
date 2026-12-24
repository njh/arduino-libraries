class Library < Sequel::Model
  plugin :serialization, :json, :types, :architectures

  # Only architectures that are a single word get their own page.
  # They are converted to lower case, as the index has lots of variations.
  ARCHITECTURE_NAME = /\A\w+\z/

  many_to_one :author
  many_to_one :license
  one_to_many :versions, order: :position
  one_to_one :latest_version, class: :Version, conditions: { position: 0 }

  dataset_module do
    def in_category(category)
      where(category: category)
    end

    def with_type(type)
      where(json_each(:types).where(Sequel[:value] => type).exists)
    end

    def with_architecture(name)
      where(json_each(:architectures).where(Sequel.function(:lower, :value) => name.downcase).exists)
    end

    # The sorted list of categories used by the libraries
    def category_names
      select(:category).distinct.order(:category).map(:category)
    end

    # The sorted list of types used by the libraries
    def type_names
      db.from(select(:types).as(:l), Sequel.function(:json_each, Sequel[:l][:types]))
        .distinct.order(:value).select_map(:value)
    end

    # The sorted list of single-word architectures used by the libraries, in lower case
    def architecture_names
      db.from(select(:architectures).as(:l), Sequel.function(:json_each, Sequel[:l][:architectures]))
        .select_map(:value).grep(ARCHITECTURE_NAME).map(&:downcase).uniq.sort
    end

    # The values in a JSON array column of each library, as a table
    def json_each(column)
      db.from(Sequel.function(:json_each, Sequel[:libraries][column]))
    end
  end

  # The architectures that have their own page: single words, in lower case
  def architecture_names
    (architectures || []).grep(ARCHITECTURE_NAME).map(&:downcase).uniq.sort
  end

  def path
    "/libraries/#{key}"
  end

  # The owner and name of the GitHub repository, separated by a slash
  def github_full_name
    "#{github_owner}/#{github_name}" unless github_owner.nil? || github_name.nil?
  end

  def github_url
    "https://github.com/#{github_full_name}" unless github_full_name.nil?
  end

  def to_s
    name
  end
end

# Table: libraries
# Columns:
#  id                | INTEGER      | PRIMARY KEY AUTOINCREMENT
#  key               | varchar(255) | NOT NULL
#  name              | varchar(255) | NOT NULL
#  author_name       | TEXT         |
#  maintainer_name   | TEXT         |
#  sentence          | TEXT         |
#  paragraph         | TEXT         |
#  website           | TEXT         |
#  repository_url    | TEXT         |
#  category          | varchar(255) | NOT NULL
#  types             | TEXT         | NOT NULL
#  architectures     | TEXT         | NOT NULL
#  author_id         | INTEGER      | NOT NULL
#  github_owner      | varchar(255) | NOT NULL
#  github_name       | varchar(255) | NOT NULL
#  license_id        | INTEGER      |
#  stargazers_count  | INTEGER      |
#  forks_count       | INTEGER      |
#  github_license    | varchar(255) |
#  github_fetched_at | timestamp    |
# Indexes:
#  libraries_author_id_index                | (author_id)
#  libraries_category_index                 | (category)
#  libraries_github_owner_github_name_index | (github_owner, github_name)
#  libraries_license_id_index               | (license_id)
#  sqlite_autoindex_libraries_1             | UNIQUE (key)
# Foreign key constraints:
#  (author_id) REFERENCES authors
#  (license_id) REFERENCES licenses
