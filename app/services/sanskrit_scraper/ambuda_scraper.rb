# frozen_string_literal: true

require "erb"
require_relative "base_scraper"

module SanskritScraper
  # Scraper for ambuda.org Sanskrit dictionary definitions
  class AmbudaScraper < BaseScraper
    BASE_URL = "https://ambuda.org/tools/dictionaries/"
    DICTIONARIES = %w[mw apte shabdasagara vacaspatyam shabdakalpadruma amara].freeze

    # Devanagari Unicode range
    DEVANAGARI_PATTERN = /[\u0900-\u097F]+/

    def scrape(word_iast, dictionaries: DICTIONARIES)
      dict_param = dictionaries.join(",")
      encoded_word = ERB::Util.url_encode(word_iast)
      url = "#{BASE_URL}#{dict_param}/#{encoded_word}"
      logger.info "\e[36m[AmbudaScraper]\e[0m Fetching: \e[33m#{url}\e[0m"

      html = fetch_html(url)
      content = extract_div_content(html, "#dict--response")
      transliterate_devanagari_to_iast(content)
    rescue NetworkError
      ""
    end

    private

    def extract_div_content(html, selector)
      doc = parse_html(html)
      element = doc.at_css(selector)
      element ? element.to_html : ""
    end

    def transliterate_devanagari_to_iast(html_content)
      return "" if html_content.blank?

      doc = Nokogiri::HTML.fragment(html_content)
      service = TransliterationService.new

      unless service.healthy?
        logger.warn "\e[33m[AmbudaScraper]\e[0m Transliteration service unavailable, returning original HTML"
        return html_content
      end

      # Find all text nodes and transliterate Devanagari
      doc.traverse do |node|
        next unless node.text?
        next unless node.content.match?(DEVANAGARI_PATTERN)

        begin
          node.content = service.transliterate(node.content, from: "Devanagari", to: "IAST")
        rescue TransliterationService::TransliterationError => e
          logger.warn "\e[33m[AmbudaScraper]\e[0m Failed to transliterate: #{e.message}"
        end
      end

      doc.to_html
    end
  end
end
