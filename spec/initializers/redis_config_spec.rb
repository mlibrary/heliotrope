# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Hyrax::RedisEventStore do
  it 'keeps Hyrax event and Resque namespaces separate' do
    connection = Hyrax.config.redis_connection
    key = "heliotrope-redis-spec-#{SecureRandom.hex(16)}"

    expect(connection).to be_a(Redis::Namespace)
    expect(Hyrax::RedisEventStore.instance).to equal(connection)
    expect(connection.namespace).to eq(Hyrax.config.redis_namespace)
    expect(Resque.redis.namespace).to eq(Settings.resque_namespace || 'heliotrope')

    begin
      connection.set(key, 'event')
      expect(connection.redis.get("#{connection.namespace}:#{key}")).to eq('event')
    ensure
      connection.del(key)
    end
  end

  it 'keeps lock keys unnamespaced, as with the previous Redis connection' do
    connection = Hyrax.config.redis_connection
    key = "heliotrope-redis-spec-#{SecureRandom.hex(16)}"
    lock = Hyrax::LockManager.new(5000, 1, 1)

    expect do
      lock.lock(key) do
        expect(connection.redis.exists?(key)).to be true
        expect(connection.redis.exists?("#{connection.namespace}:#{key}")).to be false
      end
    end.not_to output(/Passing 'with' command/).to_stderr

    expect(connection.redis.exists?(key)).to be false
  end

  it 'reconnects Hyrax and Resque in a forked worker without changing the queue namespace' do
    skip 'fork is unavailable' unless Process.respond_to?(:fork)

    connection = Hyrax.config.redis_connection.redis
    expect(connection.ping).to eq('PONG')
    expect(Resque.redis.ping).to eq('PONG')
    reader, writer = IO.pipe

    pid = fork do
      reader.close
      job = Object.new
      job.define_singleton_method(:perform) do
        writer.write([connection.ping, Resque.redis.ping, Resque.redis.namespace].join(','))
      end
      worker = Resque::Worker.new('redis-config-spec')
      worker.define_singleton_method(:report_failed_job) { |_job, error| writer.write("ERROR: #{error.message}") }
      worker.perform(job)
      writer.close
      exit! 0
    end
    writer.close
    result = reader.read
    reader.close
    _pid, status = Process.wait2(pid)

    expect(status.success?).to be true
    expect(result).to eq("PONG,PONG,#{Settings.resque_namespace || 'heliotrope'}")
    expect(connection.ping).to eq('PONG')
    expect(Resque.redis.ping).to eq('PONG')
  end

  it 'retains the Resque namespace when Passenger starts a forked worker' do
    skip 'fork is unavailable' unless Process.respond_to?(:fork)

    reader, writer = IO.pipe
    pid = fork do
      reader.close
      passenger = Module.new do
        class << self
          attr_accessor :worker_hook

          def on_event(_event, &block)
            self.worker_hook = block
          end
        end
      end
      Object.const_set(:PhusionPassenger, passenger)
      load Rails.root.join('config', 'initializers', 'redis_config.rb')
      Hyrax.config.redis_connection.redis.ping
      Resque.redis.ping
      passenger.worker_hook.call(true)
      writer.write([Hyrax.config.redis_connection.redis.ping, Resque.redis.ping, Resque.redis.namespace].join(','))
      writer.close
      exit! 0
    end
    writer.close
    result = reader.read
    reader.close
    _pid, status = Process.wait2(pid)

    expect(status.success?).to be true
    expect(result).to eq("PONG,PONG,#{Settings.resque_namespace || 'heliotrope'}")
  end
end
