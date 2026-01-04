# frozen_string_literal: true

require "open-uri"
require "nokogiri"
require_relative "errors"

module SanskritScraper
  # Base class that provides shared functionality for all scrapers
  class BaseScraper
    attr_reader :logger

    def initialize(logger: nil)
      @logger = logger || Rails.logger
    end

    def scrape(_word_iast)
      raise NotImplementedError, "Subclasses must implement #scrape"
    end

    protected

    def fetch_html(url)
      URI.open(url, &:read)
    rescue OpenURI::HTTPError => e
      logger.error "HTTP error fetching #{url}: #{e.message}"
      raise NetworkError, "HTTP error: #{e.message}"
    rescue StandardError => e
      logger.error "Error fetching #{url}: #{e.message}"
      raise NetworkError, "Failed to fetch URL: #{e.message}"
    end

    def parse_html(html)
      Nokogiri::HTML(html)
    rescue StandardError => e
      logger.error "Error parsing HTML: #{e.message}"
      raise ParsingError, "Failed to parse HTML: #{e.message}"
    end
  end
end
