class SyncGemMetadataJob < ApplicationJob
  queue_as :default

  retry_on Net::OpenTimeout, Net::ReadTimeout, SocketError, wait: :polynomially_longer, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform(ruby_gem_id)
    ruby_gem = RubyGem.find(ruby_gem_id)
    result = RubygemsSyncService.new(ruby_gem).call

    unless result.success?
      Rails.logger.warn("[SyncGemMetadataJob] Could not sync #{ruby_gem.name}: #{result.error}")
    end
  end
end
