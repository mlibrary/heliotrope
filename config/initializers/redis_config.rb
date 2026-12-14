# frozen_string_literal: true

require 'redis'
require Rails.root.join('lib', 'heliotrope', 'redis_namespace')

config = YAML.safe_load(ERB.new(IO.read(Rails.root.join('config', 'redis.yml'))).result)[Rails.env].with_indifferent_access
Hyrax.config.redis_connection = Heliotrope::RedisNamespace.new(Hyrax.config.redis_namespace,
                                                               redis: Redis.new(config.merge(thread_safe: true)))

if defined?(PhusionPassenger)
  PhusionPassenger.on_event(:starting_worker_process) do |forked|
    if forked
      Hyrax.config.redis_connection.redis.disconnect!
      Resque.redis.reconnect
    end
  end
end
