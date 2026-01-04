# frozen_string_literal: true

require "erb"
require_relative "base_scraper"

module SanskritScraper
  # Scraper for ambuda.org Sanskrit dictionary definitions
  class AmbudaScraper < BaseScraper
    BASE_URL = "https://ambuda.org/tools/dictionaries/"
    DICTIONARIES = %w[mw apte shabdasagara vacaspatyam shabdakalpadruma amara].freeze

    def scrape(word_iast, dictionaries: DICTIONARIES)
      dict_param = dictionaries.join(",")
      encoded_word = ERB::Util.url_encode(word_iast)
      url = "#{BASE_URL}#{dict_param}/#{encoded_word}"

      html = fetch_html(url)
      extract_div_content(html, "#dict--response")
    rescue NetworkError
      ""
    end

    private

    def extract_div_content(html, selector)
      doc = parse_html(html)
      element = doc.at_css(selector)
      element ? element.to_html : ""
    end
  end
end
