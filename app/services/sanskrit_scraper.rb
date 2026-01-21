# frozen_string_literal: true

module SanskritScraper
  class Error < StandardError; end
  class NetworkError < Error; end
  class ParsingError < Error; end
end
