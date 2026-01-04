require "test_helper"

# Ensure all SanskritScraper classes are loaded for testing
require_relative "../../app/services/sanskrit_scraper/client"

class SanskritScraperTest < ActiveSupport::TestCase
  # Disable fixtures for this test since it's a pure service test
  self.use_instantiated_fixtures = false
  self.fixture_table_names = []

  # ==========================================================================
  # IastConverter Tests
  # ==========================================================================

  test "IastConverter converts long vowels to short" do
    assert_equal "a", SanskritScraper::IastConverter.to_ascii("ā")
    assert_equal "i", SanskritScraper::IastConverter.to_ascii("ī")
    assert_equal "u", SanskritScraper::IastConverter.to_ascii("ū")
  end

  test "IastConverter converts vocalic r to ri" do
    assert_equal "ri", SanskritScraper::IastConverter.to_ascii("ṛ")
    assert_equal "rr", SanskritScraper::IastConverter.to_ascii("ṝ")
  end

  test "IastConverter converts sibilants to sh" do
    assert_equal "sh", SanskritScraper::IastConverter.to_ascii("ś")
    assert_equal "sh", SanskritScraper::IastConverter.to_ascii("ṣ")
  end

  test "IastConverter converts retroflex consonants" do
    assert_equal "t", SanskritScraper::IastConverter.to_ascii("ṭ")
    assert_equal "d", SanskritScraper::IastConverter.to_ascii("ḍ")
    assert_equal "n", SanskritScraper::IastConverter.to_ascii("ṇ")
  end

  test "IastConverter converts anusvara and visarga" do
    assert_equal "m", SanskritScraper::IastConverter.to_ascii("ṃ")
    assert_equal "h", SanskritScraper::IastConverter.to_ascii("ḥ")
  end

  test "IastConverter converts full words" do
    assert_equal "shiva", SanskritScraper::IastConverter.to_ascii("śiva")
    assert_equal "krishna", SanskritScraper::IastConverter.to_ascii("kṛṣṇa")
    assert_equal "rama", SanskritScraper::IastConverter.to_ascii("rāma")
    assert_equal "vishnu", SanskritScraper::IastConverter.to_ascii("viṣṇu")
  end

  test "IastConverter preserves non-IAST characters" do
    assert_equal "abc", SanskritScraper::IastConverter.to_ascii("abc")
    assert_equal "test123", SanskritScraper::IastConverter.to_ascii("test123")
  end

  test "IastConverter handles uppercase IAST" do
    assert_equal "A", SanskritScraper::IastConverter.to_ascii("Ā")
    assert_equal "Sh", SanskritScraper::IastConverter.to_ascii("Ś")
  end

  # ==========================================================================
  # BaseScraper Tests
  # ==========================================================================

  test "BaseScraper raises NotImplementedError for scrape" do
    scraper = SanskritScraper::BaseScraper.new
    assert_raises(NotImplementedError) do
      scraper.scrape("test")
    end
  end

  test "BaseScraper uses Rails.logger by default" do
    scraper = SanskritScraper::BaseScraper.new
    assert_equal Rails.logger, scraper.logger
  end

  test "BaseScraper accepts custom logger" do
    custom_logger = Logger.new($stdout)
    scraper = SanskritScraper::BaseScraper.new(logger: custom_logger)
    assert_equal custom_logger, scraper.logger
  end

  test "BaseScraper fetch_html raises NetworkError on HTTP error" do
    scraper = SanskritScraper::BaseScraper.new
    URI.stubs(:open).raises(OpenURI::HTTPError.new("404 Not Found", StringIO.new))

    assert_raises(SanskritScraper::NetworkError) do
      scraper.send(:fetch_html, "https://example.com")
    end
  end

  test "BaseScraper fetch_html raises NetworkError on connection error" do
    scraper = SanskritScraper::BaseScraper.new
    URI.stubs(:open).raises(SocketError.new("Connection refused"))

    assert_raises(SanskritScraper::NetworkError) do
      scraper.send(:fetch_html, "https://example.com")
    end
  end

  test "BaseScraper parse_html returns Nokogiri document" do
    scraper = SanskritScraper::BaseScraper.new
    html = "<html><body><p>Test</p></body></html>"

    doc = scraper.send(:parse_html, html)

    assert_instance_of Nokogiri::HTML4::Document, doc
    assert_equal "Test", doc.at_css("p").text
  end

  # ==========================================================================
  # WisdomLibraryScraper Tests
  # ==========================================================================

  test "WisdomLibraryScraper constructs correct URL with IAST conversion" do
    scraper = SanskritScraper::WisdomLibraryScraper.new

    # Mock fetch_html to capture the URL
    captured_url = nil
    scraper.stubs(:fetch_html).with { |url| captured_url = url; true }.returns(nil)

    scraper.scrape("śiva")

    assert_equal "https://www.wisdomlib.org/definition/shiva", captured_url
  end

  test "WisdomLibraryScraper returns empty string when no HTML fetched" do
    scraper = SanskritScraper::WisdomLibraryScraper.new
    scraper.stubs(:fetch_html).returns(nil)

    result = scraper.scrape("test")

    assert_equal "", result
  end

  test "WisdomLibraryScraper returns empty string when sanskrit node not found" do
    scraper = SanskritScraper::WisdomLibraryScraper.new
    html = "<html><body><div id='other'>Content</div></body></html>"
    scraper.stubs(:fetch_html).returns(html)

    result = scraper.scrape("test")

    assert_equal "", result
  end

  test "WisdomLibraryScraper extracts content after sanskrit node" do
    scraper = SanskritScraper::WisdomLibraryScraper.new
    html = <<~HTML
      <html>
        <body>
          <div id="sanskrit">Sanskrit Section</div>
          <p>Definition 1</p>
          <p>Definition 2</p>
          <section class="suffix context">Stop here</section>
        </body>
      </html>
    HTML
    scraper.stubs(:fetch_html).returns(html)

    result = scraper.scrape("test")

    assert_includes result, "Definition 1"
    assert_includes result, "Definition 2"
    refute_includes result, "Stop here"
  end

  test "WisdomLibraryScraper skips cat-toolbar elements" do
    scraper = SanskritScraper::WisdomLibraryScraper.new
    html = <<~HTML
      <html>
        <body>
          <div id="sanskrit">Sanskrit Section</div>
          <p>Keep this</p>
          <div class="cat-toolbar">Skip this</div>
          <p>Keep this too</p>
        </body>
      </html>
    HTML
    scraper.stubs(:fetch_html).returns(html)

    result = scraper.scrape("test")

    assert_includes result, "Keep this"
    assert_includes result, "Keep this too"
    refute_includes result, "Skip this"
  end

  test "WisdomLibraryScraper stops at section with suffix and context classes" do
    scraper = SanskritScraper::WisdomLibraryScraper.new
    html = <<~HTML
      <html>
        <body>
          <div id="sanskrit">Sanskrit Section</div>
          <p>Include this</p>
          <section class="suffix context">Stop marker</section>
          <p>Do not include this</p>
        </body>
      </html>
    HTML
    scraper.stubs(:fetch_html).returns(html)

    result = scraper.scrape("test")

    assert_includes result, "Include this"
    refute_includes result, "Do not include this"
    refute_includes result, "Stop marker"
  end

  test "WisdomLibraryScraper returns empty string on NetworkError" do
    scraper = SanskritScraper::WisdomLibraryScraper.new
    scraper.stubs(:fetch_html).raises(SanskritScraper::NetworkError.new("Connection failed"))

    result = scraper.scrape("test")

    assert_equal "", result
  end

  # ==========================================================================
  # AmbudaScraper Tests
  # ==========================================================================

  test "AmbudaScraper constructs correct URL with default dictionaries" do
    scraper = SanskritScraper::AmbudaScraper.new

    captured_url = nil
    scraper.stubs(:fetch_html).with { |url| captured_url = url; true }.returns("<html></html>")

    scraper.scrape("dharma")

    expected_url = "https://ambuda.org/tools/dictionaries/mw,apte,shabdasagara,vacaspatyam,shabdakalpadruma,amara/dharma"
    assert_equal expected_url, captured_url
  end

  test "AmbudaScraper URL encodes IAST characters" do
    scraper = SanskritScraper::AmbudaScraper.new

    captured_url = nil
    scraper.stubs(:fetch_html).with { |url| captured_url = url; true }.returns("<html></html>")

    scraper.scrape("śiva")

    assert_includes captured_url, "%C5%9Biva"
  end

  test "AmbudaScraper accepts custom dictionary list" do
    scraper = SanskritScraper::AmbudaScraper.new

    captured_url = nil
    scraper.stubs(:fetch_html).with { |url| captured_url = url; true }.returns("<html></html>")

    scraper.scrape("test", dictionaries: %w[mw apte])

    assert_includes captured_url, "mw,apte"
    refute_includes captured_url, "shabdasagara"
  end

  test "AmbudaScraper extracts dict-response div content" do
    scraper = SanskritScraper::AmbudaScraper.new
    html = <<~HTML
      <html>
        <body>
          <div id="dict--response">
            <p>Dictionary entry content</p>
          </div>
        </body>
      </html>
    HTML
    scraper.stubs(:fetch_html).returns(html)

    result = scraper.scrape("test")

    assert_includes result, "Dictionary entry content"
    assert_includes result, "dict--response"
  end

  test "AmbudaScraper returns empty string when dict-response not found" do
    scraper = SanskritScraper::AmbudaScraper.new
    html = "<html><body><div id='other'>Content</div></body></html>"
    scraper.stubs(:fetch_html).returns(html)

    result = scraper.scrape("test")

    assert_equal "", result
  end

  test "AmbudaScraper returns empty string on NetworkError" do
    scraper = SanskritScraper::AmbudaScraper.new
    scraper.stubs(:fetch_html).raises(SanskritScraper::NetworkError.new("Connection failed"))

    result = scraper.scrape("test")

    assert_equal "", result
  end

  # ==========================================================================
  # Client Tests
  # ==========================================================================

  test "Client uses Rails.logger by default" do
    client = SanskritScraper::Client.new
    assert_equal Rails.logger, client.logger
  end

  test "Client accepts custom logger" do
    custom_logger = Logger.new($stdout)
    client = SanskritScraper::Client.new(logger: custom_logger)
    assert_equal custom_logger, client.logger
  end

  test "Client scrape_word returns hash with results from specified sources" do
    client = SanskritScraper::Client.new

    SanskritScraper::WisdomLibraryScraper.any_instance.stubs(:scrape).returns("<p>Wisdom content</p>")
    SanskritScraper::AmbudaScraper.any_instance.stubs(:scrape).returns("<p>Ambuda content</p>")

    result = client.scrape_word("dharma")

    assert_instance_of Hash, result
    assert_equal "<p>Wisdom content</p>", result[:wisdom_library]
    assert_equal "<p>Ambuda content</p>", result[:ambuda]
  end

  test "Client scrape_word respects sources parameter" do
    client = SanskritScraper::Client.new

    SanskritScraper::WisdomLibraryScraper.any_instance.stubs(:scrape).returns("<p>Wisdom content</p>")

    result = client.scrape_word("dharma", sources: [ :wisdom_library ])

    assert_equal 1, result.keys.size
    assert_equal "<p>Wisdom content</p>", result[:wisdom_library]
    refute result.key?(:ambuda)
  end

  test "Client scrape_word handles scraper errors gracefully" do
    client = SanskritScraper::Client.new

    SanskritScraper::WisdomLibraryScraper.any_instance.stubs(:scrape).raises(SanskritScraper::Error.new("Failed"))
    SanskritScraper::AmbudaScraper.any_instance.stubs(:scrape).returns("<p>Ambuda content</p>")

    result = client.scrape_word("dharma")

    assert_equal "", result[:wisdom_library]
    assert_equal "<p>Ambuda content</p>", result[:ambuda]
  end

  test "Client scrape_combined combines results from both sources" do
    client = SanskritScraper::Client.new

    SanskritScraper::WisdomLibraryScraper.any_instance.stubs(:scrape).returns("<p>Wisdom content</p>")
    SanskritScraper::AmbudaScraper.any_instance.stubs(:scrape).returns("<p>Ambuda content</p>")

    result = client.scrape_combined("dharma")

    assert_includes result, "wisdomlib-container"
    assert_includes result, "Wisdom content"
    assert_includes result, "ambuda-container"
    assert_includes result, "Ambuda content"
  end

  test "Client scrape_combined includes WisdomLib header" do
    client = SanskritScraper::Client.new

    SanskritScraper::WisdomLibraryScraper.any_instance.stubs(:scrape).returns("<p>Content</p>")
    SanskritScraper::AmbudaScraper.any_instance.stubs(:scrape).returns("")

    result = client.scrape_combined("dharma")

    assert_includes result, "WisdomLib Definitions"
  end

  test "Client scrape_combined succeeds with only WisdomLibrary results" do
    client = SanskritScraper::Client.new

    SanskritScraper::WisdomLibraryScraper.any_instance.stubs(:scrape).returns("<p>Wisdom only</p>")
    SanskritScraper::AmbudaScraper.any_instance.stubs(:scrape).returns("")

    result = client.scrape_combined("dharma")

    assert_includes result, "Wisdom only"
    refute_includes result, "ambuda-container"
  end

  test "Client scrape_combined succeeds with only Ambuda results" do
    client = SanskritScraper::Client.new

    SanskritScraper::WisdomLibraryScraper.any_instance.stubs(:scrape).returns("")
    SanskritScraper::AmbudaScraper.any_instance.stubs(:scrape).returns("<p>Ambuda only</p>")

    result = client.scrape_combined("dharma")

    assert_includes result, "Ambuda only"
    refute_includes result, "wisdomlib-container"
  end

  test "Client scrape_combined raises error when both sources fail" do
    client = SanskritScraper::Client.new

    SanskritScraper::WisdomLibraryScraper.any_instance.stubs(:scrape).returns("")
    SanskritScraper::AmbudaScraper.any_instance.stubs(:scrape).returns("")

    error = assert_raises(SanskritScraper::Error) do
      client.scrape_combined("dharma")
    end

    assert_includes error.message, "All scraping sources failed"
  end

  test "Client scrape_combined handles WisdomLibrary exception gracefully" do
    client = SanskritScraper::Client.new

    SanskritScraper::WisdomLibraryScraper.any_instance.stubs(:scrape).raises(SanskritScraper::NetworkError.new("Failed"))
    SanskritScraper::AmbudaScraper.any_instance.stubs(:scrape).returns("<p>Ambuda content</p>")

    result = client.scrape_combined("dharma")

    assert_includes result, "Ambuda content"
  end

  test "Client scrape_combined handles Ambuda exception gracefully" do
    client = SanskritScraper::Client.new

    SanskritScraper::WisdomLibraryScraper.any_instance.stubs(:scrape).returns("<p>Wisdom content</p>")
    SanskritScraper::AmbudaScraper.any_instance.stubs(:scrape).raises(SanskritScraper::NetworkError.new("Failed"))

    result = client.scrape_combined("dharma")

    assert_includes result, "Wisdom content"
  end

  test "Client scrape_word handles unknown source gracefully" do
    client = SanskritScraper::Client.new

    # scrape_word catches errors and returns empty string for failed sources
    result = client.scrape_word("dharma", sources: [ :unknown_source ])

    assert_equal "", result[:unknown_source]
  end

  test "Client scraper_for raises error for unknown source" do
    client = SanskritScraper::Client.new

    error = assert_raises(SanskritScraper::Error) do
      client.send(:scraper_for, :unknown_source)
    end

    assert_includes error.message, "Unknown source"
  end

  # ==========================================================================
  # Error Classes Tests
  # ==========================================================================

  test "Error is a StandardError" do
    assert SanskritScraper::Error < StandardError
  end

  test "NetworkError is an Error" do
    assert SanskritScraper::NetworkError < SanskritScraper::Error
  end

  test "ParsingError is an Error" do
    assert SanskritScraper::ParsingError < SanskritScraper::Error
  end
end
