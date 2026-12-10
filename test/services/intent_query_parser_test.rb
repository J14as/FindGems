require "test_helper"

class IntentQueryParserTest < ActiveSupport::TestCase
  test "extracts core intent and domain synonyms from natural language LLM query" do
    result = IntentQueryParser.parse("Need to Integrate LLM models")

    assert result.natural_language?
    assert_equal [ "llm" ], result.core_tokens
    assert_includes result.expanded_tokens, "openai"
    assert_includes result.expanded_tokens, "ruby_llm"
    assert_includes result.search_queries, "llm"
    assert_includes result.search_queries, "openai"
  end

  test "extracts meaningful tokens for arbitrary unmapped queries" do
    result = IntentQueryParser.parse("Looking for a gem to parse RSS feeds in Rails")

    assert result.natural_language?
    assert_includes result.core_tokens, "parse"
    assert_includes result.core_tokens, "rss"
    assert_includes result.core_tokens, "feeds"
    assert result.search_queries.any? { |q| q.include?("rss") }
  end

  test "keeps direct gem names intact" do
    result = IntentQueryParser.parse("pretty_irb")

    assert_not result.natural_language?
    assert_equal [ "pretty_irb" ], result.core_tokens
    assert_equal [ "pretty_irb" ], result.search_queries
  end
end
