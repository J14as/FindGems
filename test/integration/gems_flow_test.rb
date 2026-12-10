require "test_helper"

class GemsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @category = Category.create!(name: "Performance & Database", icon: "bolt", description: "Speed up Rails.")
    @bullet = RubyGem.create!(
      category: @category,
      name: "bullet",
      tagline: "Kill N+1 queries and unused eager loading.",
      problem_solved: "Detects N+1 queries during development.",
      quick_start_guide: "```ruby\nBullet.enable = true\n```",
      when_to_use: "Use in development and test.",
      rails_builtin_alternative: "Rails strict_loading catches lazy loading.",
      latest_version: "8.0.1",
      downloads_count: 112_000_000
    )
    tag = FeatureTag.create!(name: "N+1 query detection")
    GemFeature.create!(ruby_gem: @bullet, feature_tag: tag, relevance_score: 100)
  end

  test "home page renders instant search, theme switcher, and hides add/curate buttons" do
    get root_path
    assert_response :success
    assert_select "turbo-frame#gem_results"
    assert_select "a", text: "bullet"
    assert_select "button[aria-label='Toggle light and dark mode']"
    assert_select "button[aria-label='Open theme settings']"
    %w[clay glass paper retro neumorph minimal].each do |theme_id|
      assert_select "button[data-theme-value='#{theme_id}']"
    end
    assert_select "a", text: /Curator Studio/i, count: 0
    assert_select "a", text: /\+ Add Gem/i, count: 0
  end

  test "Turbo Frame feature search filters matching gems" do
    stub_request(:get, "https://rubygems.org/api/v1/search.json?query=N%2B1")
      .to_return(status: 200, body: [].to_json)

    get gems_path(q: "N+1"), headers: { "Turbo-Frame" => "gem_results" }
    assert_response :success
    assert_select "turbo-frame#gem_results" do
      assert_select "a", text: "bullet"
    end
  end

  test "search displays live RubyGems.org results for uncurated gems" do
    Rails.cache.clear
    stub_request(:get, "https://rubygems.org/api/v1/gems/pagy.json")
      .to_return(status: 404)
    stub_request(:get, "https://rubygems.org/api/v1/search.json?query=pagy")
      .to_return(
        status: 200,
        body: [
          {
            name: "pagy",
            version: "43.8.9",
            downloads: 49_895_889,
            info: "Agnostic pagination in plain ruby."
          }
        ].to_json
      )

    get gems_path(q: "pagy"), headers: { "Turbo-Frame" => "gem_results" }
    assert_response :success
    assert_match(/Live from RubyGems\.org/, response.body)
    assert_select "a", text: "pagy"
  end

  test "live gem detail page fetches from RubyGems.org when not curated locally" do
    Rails.cache.clear
    stub_request(:get, "https://rubygems.org/api/v1/gems/pagy.json")
      .to_return(
        status: 200,
        body: {
          name: "pagy",
          version: "43.8.9",
          downloads: 49_895_889,
          info: "Agnostic pagination in plain ruby.",
          authors: "Domizio Demichelis",
          licenses: [ "MIT" ]
        }.to_json
      )

    get gem_path("pagy")
    assert_response :success
    assert_select "h1", text: "pagy"
    assert_match(/Live RubyGems\.org Data/, response.body)
  end

  test "natural language LLM query understands intent and surfaces live RubyGems.org gems" do
    Rails.cache.clear
    stub_request(:get, %r{https://rubygems\.org/api/v1/gems/.*\.json})
      .to_return(status: 404)
    stub_request(:get, "https://rubygems.org/api/v1/search.json?query=llm")
      .to_return(
        status: 200,
        body: [
          {
            name: "ruby_llm",
            version: "2.2.3",
            downloads: 950_000,
            info: "One delightful Ruby way to work with AI and LLMs."
          }
        ].to_json
      )
    stub_request(:get, %r{https://rubygems\.org/api/v1/search\.json\?query=(openai|anthropic|langchain)})
      .to_return(status: 200, body: [].to_json)

    get gems_path(q: "Need to Integrate LLM models"), headers: { "Turbo-Frame" => "gem_results" }
    assert_response :success
    assert_match(/Understood intent/, response.body)
    assert_select "a", text: "ruby_llm"
  end

  test "empty search shows helpful empty state" do
    stub_request(:get, "https://rubygems.org/api/v1/gems/nonexistent-quantum-gem.json")
      .to_return(status: 404)
    stub_request(:get, "https://rubygems.org/api/v1/search.json?query=nonexistent-quantum-gem")
      .to_return(status: 200, body: [].to_json)

    get gems_path(q: "nonexistent-quantum-gem"), headers: { "Turbo-Frame" => "gem_results" }
    assert_response :success
    assert_match(/No gems matched that filter/, response.body)
  end

  test "compare page renders side-by-side curated and live gems" do
    Rails.cache.clear
    stub_request(:get, "https://rubygems.org/api/v1/gems/pagy.json")
      .to_return(
        status: 200,
        body: {
          name: "pagy",
          version: "43.8.9",
          downloads: 49_895_889,
          info: "Agnostic pagination in plain ruby."
        }.to_json
      )

    get compare_gems_path(gems: "bullet,pagy")
    assert_response :success
    assert_select "h1", text: "Side-by-Side Gem Comparison"
    assert_select "a", text: "bullet"
    assert_select "a", text: "pagy"
  end

  test "full gem documentation page renders Rouge code and Rails built-in comparison" do
    get gem_path(@bullet)
    assert_response :success
    assert_select "h1", text: "bullet"
    assert_match(/Rails Built-In Alternative/, response.body)
    assert_select "pre code.highlight"
  end

  test "Turbo Frame drawer request returns gem_drawer frame partial" do
    get gem_path(@bullet), headers: { "Turbo-Frame" => "gem_drawer" }
    assert_response :success
    assert_select "turbo-frame#gem_drawer" do
      assert_select "h2", text: "bullet"
    end
  end

  test "category show page lists gems in category" do
    get category_path(@category)
    assert_response :success
    assert_select "h1", text: "Performance & Database"
    assert_select "a", text: "bullet"
  end
end
