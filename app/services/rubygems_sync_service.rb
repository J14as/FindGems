require "net/http"
require "json"
require "cgi"

class RubygemsSyncService
  API_BASE_URL = "https://rubygems.org/api/v1/gems".freeze
  SEARCH_API_URL = "https://rubygems.org/api/v1/search.json".freeze

  Result = Struct.new(:success?, :data, :ruby_gem, :error, keyword_init: true)

  def self.fetch_metadata(gem_name)
    name = gem_name.to_s.strip
    return Result.new(success?: false, error: "Gem name cannot be blank") if name.blank?

    uri = URI("#{API_BASE_URL}/#{CGI.escape(name)}.json")
    response = perform_get(uri)

    case response
    when Net::HTTPSuccess
      payload = JSON.parse(response.body)
      Result.new(success?: true, data: extract_metadata(name, payload))
    when Net::HTTPNotFound
      Result.new(success?: false, error: "Gem '#{name}' was not found on RubyGems.org")
    else
      Result.new(success?: false, error: "RubyGems.org returned HTTP #{response.code}")
    end
  rescue JSON::ParserError => e
    Result.new(success?: false, error: "Invalid JSON from RubyGems.org: #{e.message}")
  rescue StandardError => e
    Result.new(success?: false, error: "Failed to reach RubyGems.org: #{e.message}")
  end

  def self.fetch_metadata_cached(gem_name)
    name = gem_name.to_s.strip
    cache_key = "rubygems_live_gem/v2/#{name.downcase}"
    cached = safe_cache_read(cache_key)
    return cached if cached&.success?

    result = fetch_metadata(name)
    safe_cache_write(cache_key, result, expires_in: 5.minutes) if result.success?
    result
  end

  def self.search_live(raw_query, exclude_names: [], limit: 15, sort: "featured")
    query = raw_query.to_s.strip.squeeze(" ")
    return [] if query.length < 2

    intent = IntentQueryParser.parse(query)
    excluded = exclude_names.map { |n| n.to_s.downcase }
    cache_key = "rubygems_live_search/v3/#{query.downcase}"

    results = safe_cache_read(cache_key)

    if results.nil?
      results = fetch_live_search_results(intent)
      # Only cache non-empty successful responses so transient timeouts never stick
      safe_cache_write(cache_key, results, expires_in: 10.minutes) if results.any?
    end

    filtered = results.reject { |item| excluded.include?(item[:name].to_s.downcase) }
    sort_live_results(filtered, intent, sort).first(limit)
  rescue StandardError => e
    Rails.logger.warn("[RubygemsSyncService.search_live] #{e.class}: #{e.message}")
    []
  end

  def self.safe_cache_read(key)
    Rails.cache.read(key)
  rescue StandardError => e
    Rails.logger.warn("[RubygemsSyncService.safe_cache_read] #{e.class}: #{e.message}")
    nil
  end

  def self.safe_cache_write(key, value, expires_in:)
    Rails.cache.write(key, value, expires_in: expires_in)
  rescue StandardError => e
    Rails.logger.warn("[RubygemsSyncService.safe_cache_write] #{e.class}: #{e.message}")
    false
  end

  def self.fetch_live_search_results(intent)
    threads = []

    # Direct exact-gem lookup if raw query (or single core token) looks like a gem identifier
    exact_candidates = []
    exact_candidates << intent.raw_query if intent.raw_query.match?(/\A[a-z0-9_.\-]+\z/i)
    if intent.core_tokens.size == 1 && intent.core_tokens.first.match?(/\A[a-z0-9_.\-]+\z/i)
      exact_candidates << intent.core_tokens.first
    end
    exact_candidates.uniq(&:downcase).each do |candidate|
      threads << Thread.new { [ :exact, fetch_metadata(candidate) ] }
    end

    # Parallel search.json queries for parsed intent keywords and synonyms
    intent.search_queries.each do |sq|
      threads << Thread.new { [ :search, query_search_endpoint(sq) ] }
    end

    by_name = {}

    threads.each do |t|
      kind, payload = t.value
      if kind == :exact
        next unless payload.success?

        item = payload.data
        by_name[item[:name].to_s.downcase] ||= item
      else
        Array(payload).each do |item|
          key = item[:name].to_s.downcase
          by_name[key] ||= item
        end
      end
    end

    by_name.values
  end

  def self.query_search_endpoint(query)
    uri = URI("#{SEARCH_API_URL}?query=#{CGI.escape(query)}")
    response = perform_get(uri)
    return [] unless response.is_a?(Net::HTTPSuccess)

    payload = JSON.parse(response.body)
    Array(payload).first(25).map { |item| extract_metadata(item["name"], item) }
  rescue StandardError => e
    Rails.logger.warn("[RubygemsSyncService.query_search_endpoint] #{query}: #{e.class}: #{e.message}")
    []
  end

  def self.sort_live_results(items, intent, sort)
    case sort.to_s
    when "recent"
      items.sort_by { |g| [ g[:last_release_at]&.to_i || 0, g[:downloads_count].to_i ] }.reverse
    when "downloads"
      items.sort_by { |g| g[:downloads_count].to_i }.reverse
    else
      items.sort_by { |g| relevance_score_for(g, intent) }.reverse
    end
  end

  def self.relevance_score_for(gem_hash, intent)
    name_down = gem_hash[:name].to_s.downcase
    summary_down = gem_hash[:summary].to_s.downcase
    raw_down = intent.raw_query.downcase

    score = 0.0
    score += 2000 if name_down == raw_down
    score += 450 if !intent.natural_language? && name_down.start_with?(raw_down)

    intent.core_tokens.each do |tok|
      score += 600 if intent.core_tokens.size == 1 && name_down == tok
      score += 220 if name_down.include?(tok)
      score += 95 if summary_down.include?(tok)
    end

    intent.expanded_tokens.each do |syn|
      score += 220 if name_down == syn
      score += 90 if name_down.include?(syn)
      score += 40 if summary_down.include?(syn)
    end

    downloads = gem_hash[:downloads_count].to_i
    score += Math.log10(downloads + 1) * 45
    score
  end

  def self.perform_get(uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.open_timeout = 8
    http.read_timeout = 14

    request = Net::HTTP::Get.new(uri.request_uri)
    request["Accept"] = "application/json"
    request["User-Agent"] = "FindGems/1.0 (https://github.com/J14as/FindGems)"

    http.request(request)
  end

  def self.extract_metadata(name, payload)
    meta = payload["metadata"].is_a?(Hash) ? payload["metadata"] : {}
    source_uri = payload["source_code_uri"].presence || meta["source_code_uri"].presence
    homepage_uri = payload["homepage_uri"].presence || meta["homepage_uri"].presence
    docs_uri = payload["documentation_uri"].presence || meta["documentation_uri"].presence
    github_uri = [ source_uri, homepage_uri ].find { |u| u&.include?("github.com") } || source_uri

    {
      name: payload["name"].presence || name,
      slug: (payload["name"].presence || name).to_s,
      latest_version: payload["version"].presence,
      downloads_count: payload["downloads"].to_i,
      version_downloads: payload["version_downloads"].to_i,
      github_url: github_uri,
      official_docs_url: docs_uri || homepage_uri,
      rubygems_url: payload["project_uri"].presence || "https://rubygems.org/gems/#{CGI.escape(name.to_s)}",
      last_release_at: parse_timestamp(payload["version_created_at"]),
      summary: payload["info"].to_s.squish.presence,
      authors: payload["authors"].to_s.presence,
      licenses: Array(payload["licenses"]).compact,
      install_command: "bundle add #{payload['name'].presence || name}"
    }
  end

  def self.parse_timestamp(raw)
    return nil if raw.blank?

    Time.zone ? Time.zone.parse(raw.to_s) : Time.parse(raw.to_s)
  rescue ArgumentError
    nil
  end

  def initialize(ruby_gem)
    @ruby_gem = ruby_gem
  end

  def call
    result = self.class.fetch_metadata(@ruby_gem.name)
    return Result.new(success?: false, ruby_gem: @ruby_gem, error: result.error) unless result.success?

    attrs = result.data
    @ruby_gem.update!(
      latest_version: attrs[:latest_version] || @ruby_gem.latest_version,
      downloads_count: attrs[:downloads_count].positive? ? attrs[:downloads_count] : @ruby_gem.downloads_count,
      last_release_at: attrs[:last_release_at] || @ruby_gem.last_release_at,
      official_docs_url: attrs[:official_docs_url].presence || @ruby_gem.official_docs_url,
      github_url: attrs[:github_url].presence || @ruby_gem.github_url,
      rubygems_url: attrs[:rubygems_url].presence || @ruby_gem.rubygems_url
    )

    Result.new(success?: true, ruby_gem: @ruby_gem, data: attrs)
  rescue ActiveRecord::RecordInvalid => e
    Result.new(success?: false, ruby_gem: @ruby_gem, error: e.message)
  end
end
