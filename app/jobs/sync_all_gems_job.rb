class SyncAllGemsJob < ApplicationJob
  queue_as :default

  def perform
    RubyGem.find_each do |ruby_gem|
      SyncGemMetadataJob.perform_later(ruby_gem.id)
    end
  end
end
