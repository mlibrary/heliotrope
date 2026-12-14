# frozen_string_literal: true

require 'redis/namespace'

module Heliotrope
  class RedisNamespace < Redis::Namespace
    # Redlock must keep using the underlying client so existing lock keys stay unprefixed.
    def with(&block)
      redis.with(&block)
    end
  end
end
