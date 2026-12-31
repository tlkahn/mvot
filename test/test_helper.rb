ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "mocha/minitest"
require_relative "support/time_limit"

TimeLimit.start

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Configure fixture class mappings for irregular plurals
    set_fixture_class lacunae: Lacuna

    # Add more helper methods to be used by all tests here...
  end
end

module IconAssertions
  # The buttons with only an icon in this part of the page, in this order, each with a tooltip and a label
  def assert_icon_buttons(names, within)
    buttons = css_select("#{within} .tool-btn")

    assert_equal names, buttons.map { |button| button["title"] }
    assert_equal names, buttons.map { |button| button["aria-label"] }
    assert buttons.all? { |button| button.at_css("svg.icon") && button.text.blank? }, "Not only icons: #{buttons.to_html}"
  end
end
ActionDispatch::IntegrationTest.include IconAssertions

module WordRows
  # Form, lemma, grammar and meaning of each word in the word analysis
  def rows_of_words
    css_select(".word-by-word-container > .word-entry").map { |row| row.element_children.map { |part| part.text.squish } }
  end
end
ActionDispatch::IntegrationTest.include WordRows

# A work with verses of the Vijñānabhairava, and manuscripts that read them differently
module WitnessData
  VERSES = {
    "VBT 1.2" => "adyāpi na nivṛtto me saṃśayaḥ parameśvara / kiṃrūpaṃ tattvato deva śabdarāśikalāmayam",
    "VBT 1.3" => "kiṃ vā navātmabhedena bhairave bhairavākṛtau / triśirobhedabhinnaṃ vā kiṃ vā śaktitrayātmakam",
    "VBT 1.18" => "śaktiśaktimator yadvad abhedaḥ sarvadā sthitaḥ / atas taddharmadharmitvāt parā śaktiḥ parātmanaḥ"
  }.freeze

  def vijnanabhairava = @vijnanabhairava ||= Work.create!(name: "Vijñānabhairava", slug: "vbt", category: Work::CATEGORIES.first)

  def verse(locus, iast = VERSES.fetch(locus), raw_line: "किं वा", **attributes)
    Line.new(work: vijnanabhairava, locus: locus, iast: iast, raw_line: raw_line, **attributes).tap { |line| line.skip_iast_sync = true }.tap(&:save!)
  end

  def manuscript(siglum, work: vijnanabhairava)
    work.manuscripts.create!(title: siglum, identifiers: { items: [ { type: "siglum", value: siglum } ] })
  end

  # A page with one line for each number. The numbers are the places of the lines in the verse
  def outline(manuscript, number, verses, attributes = {})
    page = manuscript.pages.create!(number: number, image: "#{number.to_s.rjust(64, "0")}.jpg", width: 600, height: 400, **attributes)
    verses.flat_map { |verse, places| places.map { |place| [ verse, place ] } }.each.with_index(1).map do |(verse, place), row|
      top = 50 * row
      line = page.lines.create!(key: format("p%03d.l%02d", number, row), position: row, crop_sha256: "0" * 64,
                                outline: [ [ 100, top ], [ 500, top ], [ 500, top + 40 ], [ 100, top + 40 ] ])
      line.places.create!(line: verse, position: place)
      line
    end
  end

  # Readings: the lemma => what the manuscript has instead
  def record(line, manuscript, readings, **attributes)
    readings.map { |lemma, reading| line.readings.create!(manuscript: manuscript, lemma_text: lemma, reading_text: reading, **attributes) }
  end
end
