# Extracts meaningful engineering intent keywords and RubyGem search queries
# from arbitrary natural-language developer prompts (e.g., "Need to Integrate LLM models").
class IntentQueryParser
  STOP_WORDS = %w[
    a an and any app application are as at be best build built can could create
    do does feature features find for from gem gems get handle handling help how
    i implement implementing in integrate integrating integration into is it its
    library libraries looking make manage managing model models my need needed
    needs of on or our package packages please project rails recommendations
    recommend ruby search searching setup should software solution some support
    system that the their them there this to tool tools use using want wanted
    way ways we what which with would you your
  ].freeze

  # Domain expansions to surface top RubyGems when users phrase problems conceptually
  INTENT_SYNONYMS = {
    "llm" => %w[llm openai anthropic langchain ruby_llm],
    "llms" => %w[llm openai anthropic langchain ruby_llm],
    "ai" => %w[llm openai anthropic langchain],
    "gpt" => %w[openai llm ruby_llm],
    "chatgpt" => %w[openai llm ruby_llm],
    "chatbot" => %w[llm openai langchain],
    "rag" => %w[langchain embeddings pgvector],
    "embedding" => %w[embeddings pgvector openai],
    "embeddings" => %w[embeddings pgvector openai],
    "payment" => %w[payment stripe pay activemerchant],
    "payments" => %w[payment stripe pay activemerchant],
    "gateway" => %w[payment stripe activemerchant],
    "checkout" => %w[stripe pay checkout],
    "billing" => %w[pay stripe billing],
    "subscription" => %w[pay stripe subscription],
    "subscriptions" => %w[pay stripe subscription],
    "2fa" => %w[otp two_factor rotp devise-two-factor],
    "mfa" => %w[otp two_factor rotp],
    "otp" => %w[rotp otp two_factor],
    "excel" => %w[caxlsx roo spreadsheet xlsx],
    "xlsx" => %w[caxlsx roo xlsx],
    "spreadsheet" => %w[caxlsx roo spreadsheet],
    "csv" => %w[csv smarter_csv fast_csv],
    "pdf" => %w[ferrum grover prawn wicked_pdf],
    "scrape" => %w[nokogiri ferrum mechanize],
    "scraping" => %w[nokogiri ferrum mechanize],
    "crawler" => %w[kimurai mechanize nokogiri],
    "graphql" => %w[graphql graphql-ruby],
    "oauth" => %w[omniauth oauth2 doorkeeper],
    "jwt" => %w[jwt warden-jwt_auth],
    "websocket" => %w[anycable actioncable faye-websocket],
    "realtime" => %w[anycable turbo],
    "cron" => %w[whenever sidekiq-cron good_job],
    "schedule" => %w[whenever rufus-scheduler good_job],
    "scheduler" => %w[rufus-scheduler whenever sidekiq-cron],
    "cache" => %w[redis dalli solid_cache],
    "upload" => %w[shrine carrierwave],
    "uploads" => %w[shrine carrierwave],
    "image" => %w[image_processing mini_magick ruby-vips],
    "admin" => %w[avo activeadmin administrate],
    "dashboard" => %w[avo motor-admin blazer],
    "throttle" => %w[rack-attack],
    "audit" => %w[paper_trail audited],
    "versioning" => %w[paper_trail audited],
    "tenant" => %w[acts_as_tenant apartment],
    "tenancy" => %w[acts_as_tenant apartment],
    "multitenancy" => %w[acts_as_tenant apartment],
    "flag" => %w[flipper rollout],
    "flags" => %w[flipper],
    "notification" => %w[noticed webpush],
    "notifications" => %w[noticed webpush],
    "push" => %w[noticed webpush fcm],
    "sms" => %w[twilio-ruby],
    "qr" => %w[rqrcode chunky_png],
    "qrcode" => %w[rqrcode],
    "barcode" => %w[barby rqrcode],
    "markdown" => %w[redcarpet commonmarker kramdown],
    "pagination" => %w[pagy kaminari will_paginate],
    "paginate" => %w[pagy kaminari],
    "money" => %w[money-rails money],
    "currency" => %w[money-rails money],
    "geocode" => %w[geocoder],
    "geocoding" => %w[geocoder],
    "state" => %w[aasm statesman],
    "workflow" => %w[aasm statesman]
  }.freeze

  Result = Struct.new(:raw_query, :core_tokens, :expanded_tokens, :search_queries, :natural_language?, keyword_init: true)

  def self.parse(raw_query)
    new(raw_query).parse
  end

  def initialize(raw_query)
    @raw_query = raw_query.to_s.strip.squeeze(" ")
  end

  def parse
    return Result.new(raw_query: "", core_tokens: [], expanded_tokens: [], search_queries: [], natural_language?: false) if @raw_query.blank?

    words = @raw_query.downcase.scan(/[a-z0-9_.\-+]+/)
    meaningful = words.reject { |w| STOP_WORDS.include?(w) || w.length < 2 }.uniq

    # Fallback if everything got filtered as stop-words
    meaningful = words.select { |w| w.length >= 2 }.uniq if meaningful.empty?

    natural_language = (words.size >= 3 && meaningful.size < words.size) || words.size >= 4

    expanded = []
    meaningful.each do |tok|
      synonyms = INTENT_SYNONYMS[tok]
      expanded.concat(synonyms) if synonyms
    end
    expanded = (expanded - meaningful).uniq

    queries = build_search_queries(meaningful, expanded, natural_language)

    Result.new(
      raw_query: @raw_query,
      core_tokens: meaningful,
      expanded_tokens: expanded,
      search_queries: queries,
      natural_language?: natural_language
    )
  end

  private

  def build_search_queries(meaningful, expanded, natural_language)
    queries = []

    # 1. Keep short/direct queries verbatim first (unless clearly a natural sentence)
    queries << @raw_query unless natural_language

    # 2. Core phrase without conversational filler (e.g., "qr code", "rss feed")
    if meaningful.size >= 2
      core_phrase = meaningful.first(3).join(" ")
      queries << core_phrase unless core_phrase.casecmp?(@raw_query)
    end

    # 3. Single highest-signal tokens (helps RubyGems strict AND search find "LLM" from "Need to Integrate LLM models")
    meaningful.sort_by { |t| -t.length }.first(3).each do |tok|
      queries << tok if tok.length >= 2
    end

    # 4. Domain synonym expansions (e.g., "openai", "anthropic", "ruby_llm")
    expanded.first(3).each do |syn|
      queries << syn
    end

    queries.map(&:strip).reject(&:blank?).uniq(&:downcase).first(5)
  end
end
