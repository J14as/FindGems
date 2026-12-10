namespace :gems do
  desc "Sync live metadata (version, downloads, URLs, last release) from RubyGems.org for all curated gems"
  task sync_all: :environment do
    total = RubyGem.count
    synced = 0
    failed = 0

    puts "Syncing #{total} RubyGems from RubyGems.org..."

    RubyGem.order(:name).find_each do |gem_record|
      result = RubygemsSyncService.new(gem_record).call
      if result.success?
        synced += 1
        puts "  [OK] #{gem_record.name} -> v#{gem_record.latest_version} (#{gem_record.downloads_count} downloads)"
      else
        failed += 1
        puts "  [FAIL] #{gem_record.name}: #{result.error}"
      end
    end

    puts "Done. Synced: #{synced}, Failed: #{failed}."
  end

  desc "Rebuild PostgreSQL weighted tsvector search_vector for all curated gems"
  task refresh_search: :environment do
    RubyGem.find_each(&:refresh_search_vector!)
    puts "Refreshed search_vector for #{RubyGem.count} gems."
  end
end
