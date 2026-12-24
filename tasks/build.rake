desc "Create Linked Data files"
task :build_linkeddata => ['schema_org_context.json', 'load:github'] do
  ruby 'bin/build-linkeddata.rb'
end

desc "Create HTML files"
task :build_site => ['load:github'] do
  ruby 'bin/build-site.rb'
end

desc "Create RSS Feed file"
file 'public/feed.xml' => ['load:github'] do
  ruby 'bin/build-rss-feed.rb'
end

desc "Create search index JSON file"
file 'public/search-index.json' => ['load:github'] do
  ruby 'bin/build-search-index.rb'
end

desc "Create sitemap file"
file 'public/sitemap.xml' => ['load:github'] do
  ruby 'bin/build-sitemap.rb'
end

desc "Generate all the required files in public"
task :build => [:build_linkeddata, :build_site, 'public/feed.xml', 'public/search-index.json', 'public/sitemap.xml']
