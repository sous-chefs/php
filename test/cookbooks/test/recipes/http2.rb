# frozen_string_literal: true

# Install https://pear.php.net/package/HTTP2
archive = ::File.join(Chef::Config[:file_cache_path], 'HTTP2-1.1.2.tgz')
remote_file archive do
  source 'https://pear.php.net/get/HTTP2-1.1.2.tgz'
  checksum '05cba09ab376eba62062aed5fe83dfdfc6cd43a849538e39f1212cc42d5dc68d'
  retries 3
  retry_delay 5
end

php_pear 'HTTP2' do
  version '1.1.2'
  channel 'pear.php.net'
  package_archive archive
  options '--offline'
end
