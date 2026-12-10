require "test_helper"

class AdminRubyGemsFlowTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @category = Category.create!(name: "API & Rate Limiting", icon: "globe")
    @gem = RubyGem.create!(
      category: @category,
      name: "rack-attack",
      tagline: "Block and throttle abusive HTTP traffic.",
      problem_solved: "Prevents brute-force login and scraping."
    )
  end

  test "curator studio is directly accessible without login or signup" do
    get admin_ruby_gems_path
    assert_response :success
    assert_select "h1", text: "Curator Studio"
  end

  test "curator can create a curated gem and enqueue metadata sync without login" do
    assert_enqueued_with(job: SyncGemMetadataJob) do
      assert_difference("RubyGem.count", 1) do
        post admin_ruby_gems_path, params: {
          ruby_gem: {
            category_id: @category.id,
            name: "faraday",
            tagline: "Modular HTTP client with retry middleware.",
            problem_solved: "Simplifies resilient external API calls.",
            feature_tag_list: "HTTP client, automatic retries"
          }
        }
      end
    end

    assert_redirected_to admin_ruby_gems_path
    created = RubyGem.find_by!(name: "faraday")
    assert_equal [ "HTTP client", "automatic retries" ].sort, created.feature_tags.pluck(:name).sort
  end

  test "curator can fetch RubyGems.org metadata via Turbo Stream" do
    stub_request(:get, "https://rubygems.org/api/v1/gems/faraday.json")
      .to_return(
        status: 200,
        body: {
          name: "faraday",
          version: "2.12.2",
          downloads: 410_000_000,
          source_code_uri: "https://github.com/lostisland/faraday",
          documentation_uri: "https://lostisland.github.io/faraday/"
        }.to_json
      )

    post fetch_rubygems_info_admin_ruby_gems_path,
         params: { name: "faraday" },
         headers: { "Accept" => "text/vnd.turbo-stream.html" }

    assert_response :success
    assert_match(/turbo-stream/, response.body)
    assert_match(/2\.12\.2/, response.body)
  end

  test "curator can sync an existing gem via Turbo Stream" do
    stub_request(:get, "https://rubygems.org/api/v1/gems/rack-attack.json")
      .to_return(
        status: 200,
        body: {
          name: "rack-attack",
          version: "6.7.0",
          downloads: 90_000_000
        }.to_json
      )

    post sync_admin_ruby_gem_path(@gem),
         headers: { "Accept" => "text/vnd.turbo-stream.html" }

    assert_response :success
    assert_equal "6.7.0", @gem.reload.latest_version
    assert_match(/turbo-stream/, response.body)
  end
end
