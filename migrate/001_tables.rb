Sequel.migration do
  change do
    # SPDX licence list (loaded from spdx_licences.json)
    create_table(:licenses) do
      primary_key :id
      String :spdx_id, null: false, unique: true, collate: 'NOCASE'
      String :name, null: false
      TrueClass :deprecated, null: false, default: false
    end

    # The GitHub user or organisation that owns a library's repository
    create_table(:authors) do
      primary_key :id
      String :username, null: false, unique: true, collate: 'NOCASE' # lower-case GitHub login
      String :name
    end

    create_table(:libraries) do
      primary_key :id
      String :key, null: false, unique: true # URL slug, derived from the name
      String :name, null: false
      String :author_name, text: true
      String :maintainer_name, text: true
      String :sentence, text: true
      String :paragraph, text: true
      String :website, text: true
      String :repository_url, text: true
      String :category, null: false, index: true
      String :types, text: true, null: false # JSON array
      String :architectures, text: true, null: false # JSON array, exactly as in the index
      foreign_key :author_id, :authors, null: false, index: true
      # GitHub repository, as given in the index (a few libraries share a repository)
      String :github_owner, null: false, collate: 'NOCASE'
      String :github_name, null: false, collate: 'NOCASE'
      foreign_key :license_id, :licenses, index: true, on_delete: :set_null
      index [:github_owner, :github_name]
    end

    create_table(:versions) do
      primary_key :id
      foreign_key :library_id, :libraries, null: false, on_delete: :cascade
      String :version, null: false
      Integer :position, null: false # 0 is the newest, by semantic version
      String :url, text: true
      String :archive_file_name
      Integer :size
      String :checksum
      unique [:library_id, :version]
      index [:library_id, :position]
    end
  end
end
