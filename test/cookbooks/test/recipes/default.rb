# frozen_string_literal: true

apt_update 'update'

php_install 'php'

if platform?('centos') && [7, 8, 9, 10].include?(node['platform_version'].to_i)
  %w(default override).each do |variant|
    directory "/tmp/php-ini-#{variant}"
    php_ini variant do
      conf_dir "/tmp/php-ini-#{variant}"
      directives({ 'request_order' => 'GPC' }) if variant == 'override'
    end
  end
end

# Create a test pool
php_fpm_pool 'test-pool' do
  listen_backlog 512
  request_terminate_timeout '2m'
  catch_workers_output true
  request_slowlog_timeout '5s'
  slowlog '/var/log/php-fpm-test-slow.log'
end

# Add PEAR channel
php_pear_channel 'pear.php.net' do
  action :update
end

include_recipe 'test::http2'

# Add PECL channel
php_pear_channel 'pecl.php.net' do
  action :update
end

if platform?('fedora')
  Chef::Log.warn 'Skipping PECL sync on Fedora: sync 1.1.3 does not build against Fedora latest PHP 8.5 headers'
else
  # Install https://pecl.php.net/package/sync
  pecl_method = node['pecl_method'] || 'binary'
  php_pear "sync-#{pecl_method}" do
    package_name 'sync'
    binary 'pecl' if pecl_method == 'binary'
    channel 'pecl.php.net' if pecl_method == 'channel'
    priority '50'
  end
end
