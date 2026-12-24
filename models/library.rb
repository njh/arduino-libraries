class Library < Sequel::Model
  plugin :serialization, :json, :types, :architectures

  # Only architectures that are a single word get their own page.
  # They are converted to lower case, as the index has lots of variations.
  ARCHITECTURE_NAME = /\A\w+\z/

  # Only licences that look like an SPDX identifier get their own page
  LICENSE_NAME = /\A[\w\-.]+\z/

  # The number of versions of each library that are shown on the website
  RECENT_VERSIONS = 10

  many_to_one :author
  many_to_one :license
  one_to_many :versions, order: :position
  one_to_many :recent_versions, class: :Version, order: :position, conditions: Sequel[:position] < RECENT_VERSIONS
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

    # Libraries with a licence, given its SPDX identifier
    def with_license(name)
      where(license_name_sql => name)
    end

    # Libraries with a release date for their newest version, most recent first
    def most_recent
      association_join(:latest_version)
        .exclude(Sequel[:latest_version][:released_at] => nil)
        .order(Sequel.desc(Sequel[:latest_version][:released_at]), Sequel[:libraries][:key])
        .select_all(:libraries)
    end

    def most_starred
      exclude(stargazers_count: nil).order(Sequel.desc(:stargazers_count), :key)
    end

    def most_forked
      exclude(forks_count: nil).order(Sequel.desc(:forks_count), :key)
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

    # The sorted list of licences used by the libraries
    def license_names
      distinct.select_map(license_name_sql).compact.grep(LICENSE_NAME).sort
    end

    # Library#license_name, as an SQL expression
    def license_name_sql
      spdx_id = License.where(Sequel[:licenses][:id] => Sequel[:libraries][:license_id]).select(:spdx_id)
      Sequel.function(:coalesce, spdx_id, Sequel[:libraries][:github_license])
    end

    # The values in a JSON array column of each library, as a table
    def json_each(column)
      db.from(Sequel.function(:json_each, Sequel[:libraries][column]))
    end
  end

  # The SPDX identifier of the licence given in the index,
  # or else the licence that GitHub detected in the repository
  def license_name
    license&.spdx_id || github_license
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
