require "test_helper"

class RubygemsSyncServiceTest < ActiveSupport::TestCase
  setup do
    @category = Category.create!(name: "Performance & Database", icon: "bolt")
    @ruby_gem = RubyGem.create!(
      category: @category,
      name: "bullet",
      tagline: "Kill N+1 queries in Rails.",
      problem_solved: "Detects N+1 queries in development."
    )
  end

  test "updates metadata from RubyGems.org API response" do
    payload = {
      name: "bullet",
      version: "8.0.5",
      downloads: 120_500_432,
      source_code_uri: "https://github.com/flyerhzm/bullet",
      documentation_uri: "https://rubydoc.info/gems/bullet",
      project_uri: "https://rubygems.org/gems/bullet",
      version_created_at: "2026-01-15T12:30:00Z",
      info: "Help to kill N+1 queries and unused eager loading."
    }

    stub_request(:get, "https://rubygems.org/api/v1/gems/bullet.json")
      .to_return(status: 200, body: payload.to_json, headers: { "Content-Type" => "application/json" })

    result = RubygemsSyncService.new(@ruby_gem).call

    assert result.success?
    @ruby_gem.reload
    assert_equal "8.0.5", @ruby_gem.latest_version
    assert_equal 120_500_432, @ruby_gem.downloads_count
    assert_equal "https://github.com/flyerhzm/bullet", @ruby_gem.github_url
    assert_equal "https://rubydoc.info/gems/bullet", @ruby_gem.official_docs_url
    assert_equal "https://rubygems.org/gems/bullet", @ruby_gem.rubygems_url
    assert_not_nil @ruby_gem.last_release_at
  end

  test "returns failure result when gem is not found on RubyGems.org" do
    stub_request(:get, "https://rubygems.org/api/v1/gems/bullet.json")
      .to_return(status: 404, body: "This rubygem could not be found.")

    result = RubygemsSyncService.new(@ruby_gem).call

    assert_not result.success?
    assert_match(/not found/i, result.error)
  end

  test "SyncGemMetadataJob delegates to RubygemsSyncService" do
    stub_request(:get, "https://rubygems.org/api/v1/gems/bullet.json")
      .to_return(
        status: 200,
        body: { name: "bullet", version: "8.1.0", downloads: 125_000_000 }.to_json
      )

    SyncGemMetadataJob.perform_now(@ruby_gem.id)
    assert_equal "8.1.0", @ruby_gem.reload.latest_version
  end

  test "search_live queries RubyGems.org search API and excludes curated gems" do
    Rails.cache.clear
    api_payload = [
      {
        name: "bullet",
        version: "8.0.5",
        downloads: 120_000_000,
        info: "Kill N+1 queries"
      },
      {
        name: "pagy",
        version: "43.8.9",
        downloads: 49_895_889,
        info: "Agnostic pagination in plain ruby.",
        metadata: { homepage_uri: "https://github.com/ddnexus/pagy", documentation_uri: "https://ddnexus.github.io/pagy" }
      }
    ]

    stub_request(:get, "https://rubygems.org/api/v1/search.json?query=pagination")
      .to_return(status: 200, body: api_payload.to_json)

    results = RubygemsSyncService.search_live("pagination", exclude_names: [ "bullet" ])
    assert_equal [ "pagy" ], results.map { |g| g[:name] }
    assert_equal "43.8.9", results.first[:latest_version]
    assert_equal "https://github.com/ddnexus/pagy", results.first[:github_url]
  end
end
