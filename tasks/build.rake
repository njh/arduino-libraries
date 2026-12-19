desc "Create Linked Data files"
task :build_linkeddata => ['schema_org_context.json', 'library_index_with_github.json'] do
  ruby 'bin/build-linkeddata.rb'
end

desc "Create HTML files"
task :build_site => ['library_index_with_github.json'] do
  ruby 'bin/build-site.rb'
end

desc "Create Aritecture Variants file"
file 'public/architecture-variants.html' => ['library_index_with_github.json'] do
  ruby 'bin/build-architecture-variants.rb'
end

desc "Create RSS Feed file"
file 'public/feed.xml' => ['library_index_with_github.json'] do
  ruby 'bin/build-rss-feed.rb'
end

desc "Create search index JSON file"
file 'public/search-index.json' => ['library_index_with_github.json'] do
  ruby 'bin/build-search-index.rb'
end

desc "Create sitemap file"
file 'public/sitemap.xml' => ['library_index_with_github.json'] do
  ruby 'bin/build-sitemap.rb'
end

desc "Generate all the required files in public"
task :build => [:build_linkeddata, :build_site, 'public/architecture-variants.html', 'public/feed.xml', 'public/search-index.json', 'public/sitemap.xml']
