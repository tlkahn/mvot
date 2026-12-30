require "application_system_test_case"

# The width and the fonts of a verse (#112)
class VerseCardTest < ApplicationSystemTestCase
  SCRIPTS = Line::SCRIPT_FIELDS.transform_values { |config| config[:label] }

  setup { @line = lines(:one).tap { |line| line.update_columns(iast: "jagadarṇavamagnānāṃ", sharada: "𑆘𑆓𑆢𑆫𑇀𑆟𑆮𑆩𑆓𑇀𑆤𑆳𑆤𑆳𑆁") } }

  test "each part of a verse is a line, in every script, also after coming back to the page" do
    @line.update_columns(raw_line: "किं रूपं / देव", iast: "kiṃ rūpaṃ / deva", sharada: "𑆑𑆴𑆁 / 𑆢𑆼𑆮")
    lines = { devanagari: "किं रूपं ।\nदेव ॥", iast: "kiṃ rūpaṃ\ndeva", sharada: "𑆑𑆴𑆁 𑇅\n𑆢𑆼𑆮 𑇆" }
    visit work_lines_path(@line.work)
    lines.each do |script, text|
      choose_script(script)
      assert_selector "#line-#{@line.id} .orig-text p", exact_text: text
    end

    page.execute_script("Turbo.visit('#{about_path}')")
    assert_no_selector ".line-card"
    page.go_back
    assert_selector "#line-#{@line.id} .orig-text p", exact_text: lines[:sharada]
  end

  test "the card of a verse keeps its place when its script changes" do
    show_details
    visit work_lines_path(@line.work)
    places = places_of_card { |label| find("#line-#{@line.id} label[title='#{label}']").click }
    assert_equal 1, places.values.uniq.size, "With the toggle of the verse: #{places}"

    show_details false
    visit work_lines_path(@line.work)
    places = places_of_card
    assert_equal 1, places.values.uniq.size, "With the selector in the header: #{places}"
  end

  test "a long word does not make the cards wider" do
    @line.update_columns(iast: "bhairava" * 7 + "avat")
    show_details false
    visit work_lines_path(@line.work)
    [ 620, 1000 ].each do |width|
      resize_to(width)
      places = places_of_card

      assert_equal 1, places.values.uniq.size, "At #{width} px: #{places}"
      left, card_width = places[:iast]
      assert_operator left, :>=, 0
      assert_operator left + card_width, :<=, width, "Outside of the window at #{width} px"
    end
  end

  test "in a wide window the card takes 72% of it, in the middle" do
    show_details false
    { "the list" => work_lines_path(@line.work), "the page of the verse" => line_path(@line) }.each do |name, path|
      visit path
      { 720 => 679, 1280 => 1280 * 0.72, 1440 => 1440 * 0.72, 2560 => 1260 }.each do |width, expected|
        resize_to(width)
        left, card_width = place_of_card

        assert_in_delta expected, card_width, 0.5, "In #{name} at #{width} px"
        assert_in_delta (width - expected) / 2, left, 0.5, "Not in the middle in #{name} at #{width} px"
      end
    end
  end

  test "on a phone and in reading mode the card is as wide as the text around it" do
    show_details false
    visit work_lines_path(@line.work)
    resize_to(500)
    assert_equal [ 16, 468 ], place_of_card

    resize_to(1440)
    page.execute_script("localStorage.setItem('readingMode', 'true')")
    visit work_lines_path(@line.work)
    assert_selector "body.reading-mode"
    assert_equal [ 370, 700 ], place_of_card
  end

  test "the translation keeps its font in every script" do
    show_details
    visit work_lines_path(@line.work)
    page_font = font_of("body")

    SCRIPTS.each do |script, label|
      choose_script(script)
      assert_equal page_font, font_of("#line-#{@line.id} .translation-container p"), "In #{label}"
    end
  end

  test "the verse and its words are in the font of the script" do
    visit work_lines_path(@line.work)
    fonts = { devanagari: '"Sanskrit 2003", serif', iast: font_of("body").first, sharada: '"Satisar Sharada", serif' }

    fonts.each do |script, font|
      choose_script(script)
      assert_equal font, font_of("#line-#{@line.id} .orig-text p").first
      assert_equal font, font_of("#line-#{@line.id} .decomp-text .token").first
    end
  end

  private

  def show_details(shown = true)
    visit about_path
    page.execute_script("localStorage.setItem('meta-state', arguments[0])", shown ? "visible" : "hidden")
  end

  def assert_verse_in(script)
    assert_selector "#line-#{@line.id} .orig-text p", text: @line[Line::SCRIPT_FIELDS[script][:field]]
    page.evaluate_async_script("document.fonts.ready.then(() => arguments[0]())")
  end

  # The left edge and the width of the card in each script. The block chooses the script, otherwise the selector in the header
  def places_of_card
    SCRIPTS.to_h do |script, label|
      block_given? ? yield(label) : choose_script(script)
      assert_verse_in script
      [ script, place_of_card ]
    end
  end

  def choose_script(script) = find(".script-selector").click_button(SCRIPTS[script])

  def place_of_card
    page.evaluate_script("(box => [box.left, box.width])(document.querySelector('#line-#{@line.id}').getBoundingClientRect())")
  end

  # Family, size and height of the lines
  def font_of(selector)
    page.evaluate_script("(style => [style.fontFamily, style.fontSize, style.lineHeight])(getComputedStyle(document.querySelector(#{selector.to_json})))")
  end
end
