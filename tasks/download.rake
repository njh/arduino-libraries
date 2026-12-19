def download(filename, url, accept=nil)
  args = [
    '--fail',
    '--silent',
    '--compressed',
    '--location',
    '--show-error',
    '--output', filename,
  ]
  args += ['--header', "Accept: #{accept}"] unless accept.nil?
  args << url
  sh 'curl', *args
end

desc "Download the Library Index JSON file from arduino.cc"
file 'library_index_raw.json' do |task|
  download(task.name, 'https://downloads.arduino.cc/libraries/library_index.json')
end

desc "Download extra information about repositories"
file 'repos_extras.csv' do |task|
  download(task.name, 'https://docs.google.com/spreadsheets/d/1ARqkeEmVVApylSDVZ6s_97-YtvlklE8k05F2EOlO0MY/pub?gid=278607893&single=true&output=csv')
end

desc "Download JSON context file from schema.org"
file 'schema_org_context.json' do |task|
  download(task.name, 'https://schema.org/docs/jsonldcontext.json')
end

desc "Download SPDX license data"
file 'spdx_licences.json' do |task|
  download(
    task.name,
    'https://raw.githubusercontent.com/spdx/license-list-data/master/json/licenses.json'
  )
end
