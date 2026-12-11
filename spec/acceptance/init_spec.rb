# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'resolv_conf class' do
  # The acceptance tests run in containers where /etc/resolv.conf is a bind
  # mount, so we render into a temporary file instead of touching the real
  # resolver configuration.
  let(:config_file) { '/tmp/resolv.conf.acceptance' }

  after(:all) do
    on(default, 'rm -f /tmp/resolv.conf.acceptance /tmp/resolv.conf.acceptance.update_cmd /tmp/resolv_conf_update_cmd_ran')
  end

  context 'with minimal parameters' do
    let(:pp) do
      <<~PUPPET
        class { 'resolv_conf':
          config_file    => '#{config_file}',
          manage_package => false,
          nameservers    => ['192.0.2.1', '192.0.2.2'],
        }
      PUPPET
    end

    it 'applies idempotently with no errors' do
      apply_manifest(pp, catch_failures: true)
      apply_manifest(pp, catch_changes: true)
    end

    describe file('/tmp/resolv.conf.acceptance') do
      it { is_expected.to be_file }
      it { is_expected.to be_owned_by 'root' }
      it { is_expected.to be_grouped_into 'root' }
      it { is_expected.to be_mode '644' }
      its(:content) { is_expected.to match(%r{^# File managed by puppet$}) }
      its(:content) { is_expected.to match(%r{^nameserver 192\.0\.2\.1$}) }
      its(:content) { is_expected.to match(%r{^nameserver 192\.0\.2\.2$}) }
      its(:content) { is_expected.not_to match(%r{^search }) }
    end
  end

  context 'with domainname' do
    let(:pp) do
      <<~PUPPET
        class { 'resolv_conf':
          config_file    => '#{config_file}',
          manage_package => false,
          nameservers    => ['192.0.2.1'],
          domainname     => 'example.com',
        }
      PUPPET
    end

    it 'applies idempotently with no errors' do
      apply_manifest(pp, catch_failures: true)
      apply_manifest(pp, catch_changes: true)
    end

    describe file('/tmp/resolv.conf.acceptance') do
      its(:content) { is_expected.to match(%r{^domain example\.com$}) }
      its(:content) { is_expected.to match(%r{^nameserver 192\.0\.2\.1$}) }
      its(:content) { is_expected.not_to match(%r{^search }) }
    end
  end

  context 'with searchpath as an array' do
    let(:pp) do
      <<~PUPPET
        class { 'resolv_conf':
          config_file    => '#{config_file}',
          manage_package => false,
          nameservers    => ['192.0.2.1'],
          searchpath     => ['example.com', 'example.de', 'example.com'],
        }
      PUPPET
    end

    it 'applies idempotently with no errors' do
      apply_manifest(pp, catch_failures: true)
      apply_manifest(pp, catch_changes: true)
    end

    describe file('/tmp/resolv.conf.acceptance') do
      its(:content) { is_expected.to match(%r{^search example\.com example\.de$}) }
      its(:content) { is_expected.not_to match(%r{^domain }) }
    end
  end

  context 'with searchpath as a string' do
    let(:pp) do
      <<~PUPPET
        class { 'resolv_conf':
          config_file    => '#{config_file}',
          manage_package => false,
          nameservers    => ['192.0.2.1'],
          searchpath     => 'example.com',
        }
      PUPPET
    end

    it 'applies idempotently with no errors' do
      apply_manifest(pp, catch_failures: true)
      apply_manifest(pp, catch_changes: true)
    end

    describe file('/tmp/resolv.conf.acceptance') do
      its(:content) { is_expected.to match(%r{^search example\.com$}) }
    end
  end

  context 'with options' do
    let(:pp) do
      <<~PUPPET
        class { 'resolv_conf':
          config_file    => '#{config_file}',
          manage_package => false,
          nameservers    => ['192.0.2.1'],
          options        => ['timeout:2', 'attempts:3'],
        }
      PUPPET
    end

    it 'applies idempotently with no errors' do
      apply_manifest(pp, catch_failures: true)
      apply_manifest(pp, catch_changes: true)
    end

    describe file('/tmp/resolv.conf.acceptance') do
      its(:content) { is_expected.to match(%r{^options timeout:2$}) }
      its(:content) { is_expected.to match(%r{^options attempts:3$}) }
    end
  end

  context 'with a custom mode' do
    let(:pp) do
      <<~PUPPET
        class { 'resolv_conf':
          config_file    => '#{config_file}',
          manage_package => false,
          nameservers    => ['192.0.2.1'],
          mode           => '0444',
        }
      PUPPET
    end

    it 'applies idempotently with no errors' do
      apply_manifest(pp, catch_failures: true)
      apply_manifest(pp, catch_changes: true)
    end

    describe file('/tmp/resolv.conf.acceptance') do
      it { is_expected.to be_mode '444' }
      its(:content) { is_expected.to match(%r{^nameserver 192\.0\.2\.1$}) }
    end
  end

  context 'with update_cmd' do
    let(:update_config_file) { '/tmp/resolv.conf.acceptance.update_cmd' }
    let(:marker) { '/tmp/resolv_conf_update_cmd_ran' }

    let(:pp) do
      <<~PUPPET
        class { 'resolv_conf':
          config_file    => '#{update_config_file}',
          manage_package => false,
          nameservers    => ['192.0.2.1'],
          update_cmd     => '/usr/bin/touch #{marker}',
        }
      PUPPET
    end

    it 'only runs the command when the config file changes' do
      on(default, "rm -f #{update_config_file} #{marker}")

      apply_manifest(pp, catch_failures: true)
      expect(file(marker)).to be_file

      on(default, "rm -f #{marker}")
      apply_manifest(pp, catch_changes: true)
      expect(file(marker)).not_to be_file
    end
  end

  context 'with domainname and searchpath' do
    let(:pp) do
      <<~PUPPET
        class { 'resolv_conf':
          config_file    => '#{config_file}',
          manage_package => false,
          nameservers    => ['192.0.2.1'],
          domainname     => 'example.com',
          searchpath     => ['example.com'],
        }
      PUPPET
    end

    it 'fails to compile' do
      skip 'domainname and searchpath may be combined on Solaris' if fact('os.family') == 'Solaris'

      result = apply_manifest(pp, expect_failures: true)

      expect(result.output).to match(%r{domainname and searchpath are mutually exclusive parameters})
    end
  end
end
