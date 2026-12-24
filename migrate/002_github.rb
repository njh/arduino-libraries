Sequel.migration do
  change do
    # From the GitHub repository API
    alter_table(:libraries) do
      add_column :stargazers_count, Integer
      add_column :forks_count, Integer
      add_column :github_license, String # SPDX identifier detected by GitHub, e.g. MIT or NOASSERTION
      add_column :github_fetched_at, DateTime
    end

    # From the GitHub users API
    alter_table(:authors) do
      add_column :profile_name, String
      add_column :homepage, String, text: true
      add_column :location, String
      add_column :company, String
      add_column :github_fetched_at, DateTime
    end

    # The git tag for each version, from the GitHub tags and commits APIs
    alter_table(:versions) do
      add_column :git_tag, String
      add_column :git_sha, String
      add_column :released_at, DateTime # commit date of the tag
      add_column :github_fetched_at, DateTime
    end
  end
end
