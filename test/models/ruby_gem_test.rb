require "test_helper"

class RubyGemTest < ActiveSupport::TestCase
  setup do
    @perf = Category.create!(name: "Performance", icon: "bolt")
    @jobs = Category.create!(name: "Background Jobs", icon: "queue")

    @bullet = RubyGem.create!(
      category: @perf,
      name: "bullet",
      tagline: "Kill N+1 queries and unused eager loading in Rails.",
      problem_solved: "Detects N+1 queries in development and test.",
      rails_builtin_alternative: "Rails strict_loading enforces eager loading.",
      downloads_count: 100_000_000,
      featured: true
    )
    @prosopite = RubyGem.create!(
      category: @perf,
      name: "prosopite",
      tagline: "Zero-false-positive N+1 detector via SQL fingerprinting.",
      problem_solved: "Detects N+1 queries across raw SQL and background jobs.",
      downloads_count: 1_900_000
    )
    @good_job = RubyGem.create!(
      category: @jobs,
      name: "good_job",
      tagline: "Postgres-based Active Job backend with cron and concurrency locks.",
      problem_solved: "Provides transactional background jobs and prevents duplicate job execution.",
      downloads_count: 14_000_000
    )

    tag_n1 = FeatureTag.create!(name: "N+1 query detection")
    tag_dup = FeatureTag.create!(name: "prevent duplicate jobs")

    GemFeature.create!(ruby_gem: @bullet, feature_tag: tag_n1, relevance_score: 100)
    GemFeature.create!(ruby_gem: @prosopite, feature_tag: tag_n1, relevance_score: 85)
    GemFeature.create!(ruby_gem: @good_job, feature_tag: tag_dup, relevance_score: 95)
  end

  test "requires name, slug, tagline, and problem_solved" do
    gem_record = RubyGem.new(category: @perf)
    assert_not gem_record.valid?
    assert_includes gem_record.errors[:name], "can't be blank"
    assert_includes gem_record.errors[:tagline], "can't be blank"
    assert_includes gem_record.errors[:problem_solved], "can't be blank"
  end

  test "auto-generates defaults on validation" do
    gem_record = RubyGem.create!(
      category: @perf,
      name: "rack-attack",
      tagline: "Throttle abusive HTTP requests.",
      problem_solved: "Stops brute force login attempts."
    )

    assert_equal "rack-attack", gem_record.slug
    assert_equal "bundle add rack-attack", gem_record.install_command
    assert_equal "https://rubygems.org/gems/rack-attack", gem_record.rubygems_url
  end

  test "assigns comma-separated feature tags via feature_tag_list" do
    @bullet.update!(feature_tag_list: "N+1 query detection, SQL profiling, eager loading")
    assert_equal [ "N+1 query detection", "SQL profiling", "eager loading" ].sort,
                 @bullet.feature_tags.pluck(:name).sort
  end

  test "search_by_feature ranks higher relevance_score first for exact feature tag match" do
    results = RubyGem.search_by_feature("N+1 query detection").to_a
    assert_equal @bullet.id, results.first.id
    assert_includes results.map(&:id), @prosopite.id
    assert_not_includes results.map(&:id), @good_job.id
  end

  test "search_by_feature matches partial symbols like N+1 and phrases like prevent duplicate jobs" do
    n1_results = RubyGem.search_by_feature("N+1").map(&:name)
    assert_includes n1_results, "bullet"
    assert_includes n1_results, "prosopite"

    dup_results = RubyGem.search_by_feature("prevent duplicate jobs").map(&:name)
    assert_equal "good_job", dup_results.first
  end

  test "search_by_feature matches rails_builtin_alternative text" do
    results = RubyGem.search_by_feature("strict_loading").map(&:name)
    assert_includes results, "bullet"
  end
end
