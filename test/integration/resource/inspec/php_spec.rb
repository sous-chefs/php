# frozen_string_literal: true

describe command('php -v') do
  its('exit_status') { should eq 0 }
end

if os[:name] == 'centos' && [7, 8, 9, 10].include?(os[:release].to_i)
  describe command("php -c /tmp/php-ini-default/php.ini -r 'echo ini_get(\"request_order\");'") do
    its('stdout') { should cmp 'GP' }
  end

  describe command("php -c /tmp/php-ini-override/php.ini -r 'echo ini_get(\"request_order\");'") do
    its('stdout') { should cmp 'GPC' }
  end
end

describe command('pear list -c pear.php.net') do
  its('exit_status') { should eq 0 }
  its('stdout') { should match /^HTTP2\s+1\.1\.2\s+stable/i }
end

describe command('pear list-channels') do
  its('stdout') { should match(/pear\.php\.net/) }
  its('stdout') { should match(/pecl\.php\.net/) }
end

unless os[:family] == 'fedora'
  describe command('php --ri sync') do
    its('exit_status') { should eq 0 }
  end
end

unless os[:family] == 'redhat' || os[:family] == 'fedora'
  describe command('php -i') do
    its('stdout') { should match(/50-sync/) }
  end

  # Check if we didn't accidentally pull in Apache as a dependency (#311)
  describe package('apache2') do
    it { should_not be_installed }
  end
end
