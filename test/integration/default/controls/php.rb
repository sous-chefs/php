# frozen_string_literal: true

control 'php-default' do
  impact 1.0
  title 'The default PHP configuration matches the distribution and honours overrides'

  describe command('php -v') do
    its('exit_status') { should eq 0 }
  end

  describe command("php -c /tmp/php-ini-default/php.ini -r 'echo ini_get(\"request_order\");'") do
    its('stdout') { should cmp 'GP' }
  end

  describe command("php -c /tmp/php-ini-override/php.ini -r 'echo ini_get(\"request_order\");'") do
    its('stdout') { should cmp 'GPC' }
  end
end

control 'php-fpm-pool' do
  title 'FPM accepts the worker diagnostics and queue settings'

  describe file('/etc/php-fpm.d/test-pool.conf') do
    its('content') { should include 'listen.backlog = 512' }
    its('content') { should include 'request_terminate_timeout = 2m' }
    its('content') { should include 'catch_workers_output = yes' }
    its('content') { should include 'request_slowlog_timeout = 5s' }
    its('content') { should include 'slowlog = /var/log/php-fpm-test-slow.log' }
  end

  describe command('php-fpm -t') do
    its('exit_status') { should eq 0 }
  end
end
