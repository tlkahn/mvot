# frozen_string_literal: true

require_relative "errors"
require_relative "wisdom_library_scraper"
require_relative "ambuda_scraper"

module SanskritScraper
  # Main entry point for Sanskrit dictionary scraping
  # Combines results from multiple sources (WisdomLibrary and Ambuda)
  class Client
    attr_reader :logger

    def initialize(logger: nil)
      @logger = logger || Rails.logger
    end

    # Scrape a word from specified sources
    # @param word_iast [String] the word in IAST transliteration
    # @param sources [Array<Symbol>] which sources to scrape (:wisdom_library, :ambuda)
    # @return [Hash] results keyed by source name
    def scrape_word(word_iast, sources: [ :wisdom_library, :ambuda ])
      results = {}

      sources.each do |source|
        scraper = scraper_for(source)
        results[source] = scraper.scrape(word_iast)
      rescue Error => e
        logger.error "Error scraping #{source}: #{e.message}"
        results[source] = ""
      end

      results
    end

    # Scrape and combine results from all sources into formatted HTML
    # Uses threading to parallelize requests for better performance
    # @param word_iast [String] the word in IAST transliteration
    # @return [String] combined HTML from all sources
    def scrape_combined(word_iast)
      wisdom_thread = Thread.new { scrape_wisdom_library(word_iast) }
      ambuda_thread = Thread.new { scrape_ambuda(word_iast) }

      wisdom_html = wisdom_thread.value
      ambuda_html = ambuda_thread.value

      # Fail only if both sources failed
      if wisdom_html.blank? && ambuda_html.blank?
        raise Error, "All scraping sources failed for: #{word_iast}"
      end

      combine_results(wisdom_html, ambuda_html)
    end

    private

    def scraper_for(source)
      case source
      when :wisdom_library
        WisdomLibraryScraper.new(logger: logger)
      when :ambuda
        AmbudaScraper.new(logger: logger)
      else
        raise Error, "Unknown source: #{source}"
      end
    end

    def scrape_wisdom_library(word_iast)
      WisdomLibraryScraper.new(logger: logger).scrape(word_iast)
    rescue Error => e
      logger.error "WisdomLibrary scraping failed: #{e.message}"
      ""
    end

    def scrape_ambuda(word_iast)
      AmbudaScraper.new(logger: logger).scrape(word_iast)
    rescue Error => e
      logger.error "Ambuda scraping failed: #{e.message}"
      ""
    end

    def combine_results(wisdom_html, ambuda_html)
      parts = []

      if wisdom_html.present?
        wisdom_header = <<~HTML
          <h2 class="text-xl font-semibold mb-4 pb-2 border-b border-gray-200">
            WisdomLib Definitions
          </h2>
        HTML
        parts << "<div class='wisdomlib-container'>#{wisdom_header}#{wisdom_html}</div>"
      end

      if ambuda_html.present?
        ambuda_header = ""
        parts << "<div class='ambuda-container'>#{ambuda_header}#{ambuda_html}</div>"
      end

      parts.join
    end
  end
end
