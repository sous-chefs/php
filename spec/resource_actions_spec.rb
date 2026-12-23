# frozen_string_literal: true

require 'spec_helper'

describe 'PHP custom resource actions' do
  platform 'ubuntu', '22.04'

  context 'when installing PHP' do
    step_into :php_install

    recipe do
      php_install 'php' do
        packages %w(php-cli php-fpm)
        conf_dir '/etc/php-test'
      end
    end

    it { is_expected.to install_package('Install PHP Packages').with(package_name: %w(php-cli php-fpm)) }
    it { is_expected.to add_php_ini('ini').with(conf_dir: '/etc/php-test') }
  end

  context 'when removing a PHP configuration' do
    step_into :php_ini

    recipe do
      php_ini 'default' do
        conf_dir '/etc/php-test'
        action :remove
      end
    end

    it { is_expected.to delete_file('/etc/php-test/php.ini') }
  end

  context 'when installing an FPM pool' do
    step_into :php_fpm_pool

    recipe do
      php_fpm_pool 'www' do
        pool_dir '/etc/php-test'
        fpm_package 'php-fpm'
        default_conf '/etc/php-test/default.conf'
        service 'php-fpm'
      end
    end

    it { is_expected.to delete_file('/etc/php-test/default.conf') }
    it { is_expected.to install_package('php-fpm') }
    it { is_expected.to create_template('/etc/php-test/www.conf') }
    it { is_expected.to enable_service('php-fpm') }
  end

  context 'when removing an FPM pool' do
    step_into :php_fpm_pool

    recipe do
      php_fpm_pool 'www' do
        pool_dir '/etc/php-test'
        service 'php-fpm'
        action :uninstall
      end
    end

    it { is_expected.to delete_file('/etc/php-test/www.conf') }
  end

  context 'when discovering a missing PEAR channel' do
    step_into :php_pear_channel

    before do
      allow_any_instance_of(Chef::Provider).to receive(:shell_out!).and_raise(Mixlib::ShellOut::ShellCommandFailed)
    end

    recipe do
      php_pear_channel 'example.org' do
        action :discover
      end
    end

    it { is_expected.to run_execute('pear channel-discover example.org') }
  end

  context 'when removing an existing PEAR channel' do
    step_into :php_pear_channel

    before do
      allow_any_instance_of(Chef::Provider).to receive(:shell_out!).and_return(double('channel'))
    end

    recipe do
      php_pear_channel 'example.org' do
        action :remove
      end
    end

    it { is_expected.to run_execute('pear channel-delete example.org') }
  end

  context 'when adding a missing PEAR channel' do
    step_into :php_pear_channel

    before do
      allow_any_instance_of(Chef::Provider).to receive(:shell_out!).and_raise(Mixlib::ShellOut::ShellCommandFailed)
    end

    recipe do
      php_pear_channel 'example.org' do
        channel_xml 'https://example.org/channel.xml'
        action :add
      end
    end

    it { is_expected.to run_execute('pear channel-add https://example.org/channel.xml') }
  end

  context 'when an existing PEAR channel needs an update' do
    step_into :php_pear_channel

    before do
      allow_any_instance_of(Chef::Provider).to receive(:shell_out!).and_return(double('channel', stdout: ''))
      allow_any_instance_of(Chef::Provider).to receive(:shell_out).and_return(double('search', stdout: 'channel-update'))
    end

    recipe do
      php_pear_channel 'example.org' do
        action :update
      end
    end

    it 'updates the channel' do
      expect_any_instance_of(Chef::Provider).to receive(:shell_out!).with('pear channel-update example.org').and_return(double('channel', stdout: ''))
      chef_run
    end
  end

  context 'when declaring a PEAR installation' do
    step_into :php_pear

    before do
      allow_any_instance_of(Chef::Resource).to receive(:shell_out).and_return(double('pear', stdout: ''))
      allow_any_instance_of(Chef::Provider).to receive(:shell_out) do |_provider, command|
        double('pear', stdout: command.include?(' search') ? "Example 1.0.0 stable\n" : '')
      end
      allow_any_instance_of(Chef::Provider).to receive(:shell_out!).and_return(double('pear', stdout: ''))
    end

    recipe do
      php_pear 'Example' do
        action :install
      end
    end

    it { is_expected.to install_build_essential('') }

    it 'runs the PEAR installer for the requested package' do
      expect_any_instance_of(Chef::Provider).to receive(:shell_out!).with(/pear.* install .*Example/, hash_including(input: "\n")).and_return(double('pear', stdout: ''))
      chef_run
    end
  end

  %i(remove purge).each do |requested_action|
    context "when running #{requested_action} on an installed PEAR package" do
      step_into :php_pear

      before do
        installed = double('pear-list', stdout: "Installed packages:\nExample 1.0.0 stable\n")
        allow_any_instance_of(Chef::Resource).to receive(:shell_out).and_return(installed)
        allow_any_instance_of(Chef::Provider).to receive(:shell_out).and_return(installed)
        allow_any_instance_of(Chef::Provider).to receive(:shell_out!).and_return(double('pear', stdout: ''))
      end

      recipe do
        php_pear 'Example' do
          action requested_action
        end
      end

      it 'uninstalls the package' do
        expect_any_instance_of(Chef::Provider).to receive(:shell_out!).with(/pear uninstall.*Example/).and_return(double('pear', stdout: ''))
        chef_run
      end
    end
  end

  context 'when reinstalling a PEAR package' do
    step_into :php_pear

    before do
      allow_any_instance_of(Chef::Resource).to receive(:shell_out).and_return(double('pear-list', stdout: ''))
      allow_any_instance_of(Chef::Provider).to receive(:shell_out) do |_provider, command|
        double('pear', stdout: command.include?(' search') ? "Example 1.0.0 stable\n" : '')
      end
      allow_any_instance_of(Chef::Provider).to receive(:shell_out!).and_return(double('pear', stdout: ''))
    end

    recipe do
      php_pear 'Example' do
        version '1.0.0'
        action :reinstall
      end
    end

    it 'forces the requested version to be reinstalled' do
      expect_any_instance_of(Chef::Provider).to receive(:shell_out!).with(/pear.* install .* -f.*Example-1\.0\.0/, hash_including(input: "\n")).and_return(double('pear', stdout: ''))
      chef_run
    end
  end

  context 'when upgrading a PEAR package' do
    step_into :php_pear

    before do
      installed = double('pear-list', stdout: "Installed packages:\nExample 1.0.0 stable\n")
      allow_any_instance_of(Chef::Resource).to receive(:shell_out).and_return(installed)
      allow_any_instance_of(Chef::Provider).to receive(:shell_out).and_return(installed)
      allow_any_instance_of(Chef::Provider).to receive(:shell_out!).and_return(double('pear', stdout: ''))
      allow_any_instance_of(Chef::HTTP).to receive(:get).and_return('<a><r><s>stable</s><v>2.0.0</v></r></a>')
    end

    recipe do
      php_pear 'Example' do
        action :upgrade
      end
    end

    it 'upgrades to the current stable version' do
      expect_any_instance_of(Chef::Provider).to receive(:shell_out!).with(/pear.* upgrade .*Example-2\.0\.0/, hash_including(input: "\n")).and_return(double('pear', stdout: ''))
      chef_run
    end
  end
end

describe 'PEAR lifecycle' do
  platform 'ubuntu', '22.04'
  step_into :php_pear

  let(:installed) { "Installed packages:\nExample 1.0.0 stable\n" }

  before do
    allow_any_instance_of(Chef::Resource).to receive(:shell_out).and_return(double(stdout: installed))
    allow_any_instance_of(Chef::Provider).to receive(:shell_out).and_return(double(stdout: installed))
  end

  context 'with an installed composite version' do
    let(:installed) { "Installed packages:\nExample 1.0.0/(1.0.0 stable)\n" }

    recipe do
      php_pear 'Example' do
        version '1.0.0'
        action :upgrade
      end
    end

    it 'recognizes the installed version and skips an unnecessary upgrade' do
      expect_any_instance_of(Chef::Provider).not_to receive(:shell_out!)
      chef_run
    end
  end

  context 'with a pinned upgrade' do
    recipe do
      php_pear 'Example' do
        version '2.0.0'
        answers ['yes', '', 'no']
        timeout 120
        action :upgrade
      end
    end

    it 'sends answers on stdin and honours the timeout without consulting the registry' do
      expect_any_instance_of(Chef::HTTP).not_to receive(:get)
      expect_any_instance_of(Chef::Provider).to receive(:shell_out!).with(/upgrade .*Example-2\.0\.0/, input: "yes\n\nno\n", timeout: 120, sensitive: true).and_return(double(stdout: 'ok'))
      chef_run
    end

    it 'catches errors before a trailing summary' do
      allow_any_instance_of(Chef::Provider).to receive(:shell_out!).and_return(double(stdout: "start\nERROR: failed\nfinished"))
      expect { chef_run }.to raise_error(/PEAR reported an error/)
    end
  end

  context 'when no release matches' do
    recipe do
      php_pear 'Example' do
        action :upgrade
      end
    end

    it 'fails before passing invalid versions to upgrade' do
      allow_any_instance_of(Chef::HTTP).to receive(:get).and_return('<a><r><s>alpha</s><v>2</v></r></a>')
      expect { chef_run }.to raise_error(/No stable release/)
    end
  end

  context 'when removing a PECL module' do
    recipe do
      php_pear 'Example' do
        binary 'pecl'
        ext_conf_dir '/etc/php-test'
        action :remove
      end
    end

    it 'deletes the extension ini without enabling it' do
      expect_any_instance_of(Chef::Provider).to receive(:shell_out!).with(/pecl uninstall/).and_return(double(stdout: 'ok'))
      is_expected.to delete_file('/etc/php-test/Example.ini')
      is_expected.not_to run_execute(/phpenmod/)
    end

    context 'when already absent' do
      let(:installed) { 'Installed packages:' }

      it 'does not uninstall again' do
        expect_any_instance_of(Chef::Provider).not_to receive(:shell_out!)
        chef_run
      end
    end
  end
end

describe 'FPM worker settings' do
  step_into :php_fpm_pool
  platform 'ubuntu', '22.04'

  context 'when managing the default pool in place' do
    recipe do
      php_fpm_pool 'www' do
        pool_dir '/etc/php-test'
        default_conf '/etc/php-test/www.conf'
      end
    end

    it { is_expected.not_to delete_file('/etc/php-test/www.conf') }
    it { is_expected.to create_template('/etc/php-test/www.conf') }
    it { is_expected.not_to render_file('/etc/php-test/www.conf').with_content(/listen\.backlog|request_terminate_timeout|catch_workers_output|slowlog/) }
  end

  context 'with pool diagnostics and overload controls' do
    recipe do
      php_fpm_pool 'app' do
        pool_dir '/etc/php-test'
        listen_backlog 512
        request_terminate_timeout '2m'
        catch_workers_output false
        request_slowlog_timeout '5s'
        slowlog '/var/log/php-fpm/slow.log'
        additional_config 'ping.path' => '/ping'
      end
    end

    it 'keeps explicit false and additional settings' do
      config = '/etc/php-test/app.conf'
      is_expected.to render_file(config).with_content('listen.backlog = 512')
      is_expected.to render_file(config).with_content('request_terminate_timeout = 2m')
      is_expected.to render_file(config).with_content('catch_workers_output = no')
      is_expected.to render_file(config).with_content('request_slowlog_timeout = 5s')
      is_expected.to render_file(config).with_content('slowlog = /var/log/php-fpm/slow.log')
      is_expected.to render_file(config).with_content('ping.path = /ping')
    end
  end

  context 'when slow logging has no destination' do
    recipe do
      php_fpm_pool 'app' do
        request_slowlog_timeout '2s'
      end
    end

    it { expect { chef_run }.to raise_error(/requires slowlog/) }
  end

  context 'on demand' do
    recipe do
      php_fpm_pool 'app' do
        pool_dir '/etc/php-test'
        process_manager 'ondemand'
        listen_mode '0660'
        max_requests 0
        process_idle_timeout '30s'
      end
    end

    it 'renders socket mode and worker settings without dynamic parameters' do
      config = '/etc/php-test/app.conf'
      is_expected.to render_file(config).with_content('listen.mode = 0660')
      is_expected.to render_file(config).with_content('pm.max_requests = 0')
      is_expected.to render_file(config).with_content('pm.process_idle_timeout = 30s')
      is_expected.not_to render_file(config).with_content(/pm\.start_servers/)
    end
  end

  context 'with a dynamic pool' do
    recipe do
      php_fpm_pool 'app' do
        process_idle_timeout '30s'
      end
    end

    it { expect { chef_run }.to raise_error(/requires the ondemand/) }
  end
end

describe 'local PEAR archives' do
  platform 'ubuntu', '22.04'
  step_into :php_pear

  recipe do
    php_pear 'HTTP2' do
      package_archive '/var/cache/PEAR packages/HTTP2-1.1.2.tgz'
      version '1.1.2'
      channel 'pear.php.net'
      options '--offline'
    end
  end

  before do
    allow_any_instance_of(Chef::Resource).to receive(:shell_out).and_return(double(stdout: installed))
  end

  let(:installed) { 'Installed packages:' }

  it 'installs the archive without searching for the package' do
    expect_any_instance_of(Chef::Provider).not_to receive(:shell_out)
    expect_any_instance_of(Chef::Provider).to receive(:shell_out!).with('pear -d preferred_state=stable install -a --offline /var/cache/PEAR\ packages/HTTP2-1.1.2.tgz', hash_including(sensitive: true)).and_return(double(stdout: 'ok'))
    chef_run
  end

  context 'when the archive version is already installed' do
    let(:installed) { "Installed packages:\nHTTP2 1.1.2 stable\n" }

    it 'skips installation' do
      expect_any_instance_of(Chef::Provider).not_to receive(:shell_out!)
      chef_run
    end
  end
end
