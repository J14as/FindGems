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

  def self.search_live(raw_query, exclude_names: [], limit: 12, sort: "featured")
    query = raw_query.to_s.strip.squeeze(" ")
    return [] if query.length < 2

    excluded = exclude_names.map { |n| n.to_s.downcase }
    cache_key = "rubygems_live_search/v2/#{query.downcase}"

    results = Rails.cache.read(cache_key)

    if results.nil?
      results = fetch_live_search_results(query)
      # Only cache non-empty successful responses so transient timeouts never stick
      Rails.cache.write(cache_key, results, expires_in: 10.minutes) if results.any?
    end

    filtered = results.reject { |item| excluded.include?(item[:name].to_s.downcase) }
    sort_live_results(filtered, query, sort).first(limit)
  rescue StandardError => e
    Rails.logger.warn("[RubygemsSyncService.search_live] #{e.class}: #{e.message}")
    []
  end

  def self.fetch_live_search_results(query)
    exact_thread = if query.match?(/\A[a-z0-9_.\-]+\z/i)
      Thread.new { fetch_metadata(query) }
    end

    search_items = query_search_endpoint(query)

    # For multi-word queries that return very few hits, broaden to longest meaningful token
    if search_items.size < 3 && query.include?(" ")
      keywords = query.split(/\s+/).map { |w| w.gsub(/[^a-z0-9_.\-]/i, "") }.select { |w| w.length >= 4 }
      primary_kw = keywords.max_by(&:length)
      if primary_kw.present? && primary_kw.downcase != query.downcase
        extra = query_search_endpoint(primary_kw)
        seen = search_items.to_h { |item| [ item[:name].to_s.downcase, true ] }
        extra.each do |item|
          key = item[:name].to_s.downcase
          next if seen[key]

          seen[key] = true
          search_items << item
        end
      end
    end

    if exact_thread
      exact_result = exact_thread.value
      if exact_result.success?
        exact_item = exact_result.data
        unless search_items.any? { |i| i[:name].to_s.casecmp?(exact_item[:name].to_s) }
          search_items.unshift(exact_item)
        end
      end
    end

    search_items
  end

  def self.query_search_endpoint(query)
    uri = URI("#{SEARCH_API_URL}?query=#{CGI.escape(query)}")
    response = perform_get(uri)
    return [] unless response.is_a?(Net::HTTPSuccess)

    payload = JSON.parse(response.body)
    Array(payload).first(30).map { |item| extract_metadata(item["name"], item) }
  rescue StandardError => e
    Rails.logger.warn("[RubygemsSyncService.query_search_endpoint] #{query}: #{e.class}: #{e.message}")
    []
  end

  def self.sort_live_results(items, query, sort)
    q_down = query.downcase
    case sort.to_s
    when "recent"
      items.sort_by { |g| [ g[:last_release_at]&.to_i || 0, g[:downloads_count].to_i ] }.reverse
    when "downloads"
      items.sort_by { |g| g[:downloads_count].to_i }.reverse
    else
      items.sort_by do |g|
        name_down = g[:name].to_s.downcase
        exact = name_down == q_down ? 2 : (name_down.start_with?(q_down) ? 1 : 0)
        [ exact, g[:downloads_count].to_i ]
      end.reverse
    end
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
