# frozen_string_literal: true

require_relative "base_scraper"
require_relative "iast_converter"

module SanskritScraper
  # Scraper for wisdomlib.org Sanskrit definitions
  class WisdomLibraryScraper < BaseScraper
    BASE_URL = "https://www.wisdomlib.org/definition/"

    def scrape(word_iast)
      ascii_key = IastConverter.to_ascii(word_iast)
      url = "#{BASE_URL}#{ascii_key}"

      html = fetch_html(url)
      return "" unless html

      doc = parse_html(html)
      extract_content(doc, ascii_key)
    rescue NetworkError
      ""
    end

    private

    def extract_content(doc, ascii_key)
      start_node = doc.at_xpath('//*[@id="sanskrit"]')

      unless start_node
        logger.warn "No #sanskrit node found for #{ascii_key}"
        return ""
      end

      logger.debug "Found #sanskrit node for #{ascii_key}"
      collect_siblings(start_node, ascii_key)
    end

    def collect_siblings(start_node, ascii_key)
      collected = []
      node = start_node.next_element
      sibling_index = 0

      while node
        classes = node["class"].to_s.split
        break if stop_condition?(node, classes)

        logger.debug "Sibling #{sibling_index}: <#{node.name}> #{format_classes(classes)}"

        collected << node unless classes.include?("cat-toolbar")

        node = node.next_element
        sibling_index += 1
      end

      scraped_html = collected.map(&:to_html).join
      logger.debug "Scraped #{scraped_html.bytesize} bytes for #{ascii_key}"

      scraped_html
    end

    def stop_condition?(node, classes)
      node.name == "section" && classes.include?("suffix") && classes.include?("context")
    end

    def format_classes(classes)
      classes.empty? ? "" : "class='#{classes.join(' ')}'"
    end
  end
end
