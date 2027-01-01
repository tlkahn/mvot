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
    [ true, false ].each do |details|
      show_details details
      visit work_lines_path(@line.work)
      places = places_of_card
      assert_equal 1, places.values.uniq.size, "Details #{details ? "shown" : "hidden"}: #{places}"
    end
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

  test "a long word in the translation or the meanings is not cut off" do
    @line.update_columns(translation_en: "bhairava" * 20)
    @line.originals.first.items.first.update_columns(gloss: "bhairava" * 20)
    show_details
    visit work_lines_path(@line.work)
    [ 500, 720, 1000 ].each do |width|
      resize_to(width)
      wide, room = page.evaluate_script("(page => [page.scrollWidth, page.clientWidth])(document.querySelector('.lines-page'))")
      assert_equal room, wide, "At #{width} px"

      cut = page.evaluate_script("[...document.querySelectorAll('.verse-main, .word-entry')].filter(part => part.scrollWidth > part.clientWidth).map(part => part.className)")
      assert_empty cut, "At #{width} px"
    end
  end

  test "without the details the verses are a narrow column in the middle, with the number in the margin" do
    show_details false
    visit work_lines_path(@line.work)
    [ 720, 1280, 1440, 2560 ].each do |width|
      resize_to(width)
      left, card_width = place_of_card
      number = box_of("#line-#{@line.id} .verse-number")

      assert_equal [ (room - 560) / 2.0, 560 ], [ left, card_width ], "At #{width} px"
      assert_operator number["right"], :<, left, "The number is not in the margin at #{width} px"
      assert_operator number["left"], :>=, 0
      assert_operator number["bottom"], :<, box_of("#line-#{@line.id} .orig-text")["bottom"]
    end
    assert_selector "#line-#{@line.id} .verse-number", exact_text: "1.1"
  end

  test "in reading mode each half of a verse is one line in the middle of the card" do
    @line.update_columns(iast: "adyāpi na nivṛtto me saṃśayaḥ parameśvara / kiṃrūpaṃ tattvato deva śabdarāśikalāmayam", translation_en: "A\n\n---\n\nB")
    show_details
    page.execute_script("localStorage.setItem('readingMode', 'true')")
    visit work_lines_path(@line.work)
    choose_script_of_reader "iast"
    resize_to(1440)
    page.evaluate_async_script("document.fonts.ready.then(() => arguments[0]())")

    assert_equal 2, lines_in("#line-#{@line.id} .orig-text p")
    centres = page.evaluate_script(<<~JS)
      [...document.querySelectorAll("#line-#{@line.id} .verse-line")].map(line => {
        const range = document.createRange()
        range.selectNodeContents(line)
        const box = range.getBoundingClientRect()
        return (box.left + box.right) / 2
      })
    JS
    centres.each { |centre| assert_in_delta room / 2.0, centre, 1 }
  end

  test "a card without a translation has no gap at its end" do
    line = lines(:line_without_readings).tap { |line| line.update_columns(translation_en: nil) }
    show_details
    visit line_path(line)

    assert_in_delta 23, box_of(".line-card")["bottom"] - box_of(".orig-text")["bottom"], 1
  end

  test "where two columns begin, a half of a verse still fits into the left one" do
    @line.update_columns(iast: "adyāpi na nivṛtto me saṃśayaḥ parameśvara / kiṃrūpaṃ tattvato deva śabdarāśikalāmayam")
    show_details
    visit work_lines_path(@line.work)
    choose_script :iast
    resize_to(1000)
    page.evaluate_async_script("document.fonts.ready.then(() => arguments[0]())")

    assert_equal 2, lines_in("#line-#{@line.id} .orig-text p")
  end

  # While the reader scrolls, the address gets the verse, as in "#VBT%201.1"
  test "the script buttons work on a page opened at a verse" do
    visit work_lines_path(@line.work, anchor: "VBT%201.1")

    assert_selector ".script-btn[aria-pressed='true']", count: 1
  end

  test "with the details a wide window has the words next to the translation, and a narrow one below it" do
    show_details
    { "the list" => work_lines_path(@line.work), "the page of the verse" => line_path(@line) }.each do |name, path|
      visit path
      { 720 => 679, 999 => 679, 1000 => 924, 1280 => 924, 1440 => 1440 * 0.72, 2560 => 1260 }.each do |width, expected|
        resize_to(width)
        left, card_width = place_of_card
        translation, words = %w[.translation-container .word-by-word-container].map { |part| box_of("#line-#{@line.id} #{part}") }

        assert_in_delta [ expected, room - 32 ].min, card_width, 0.5, "In #{name} at #{width} px"
        assert_in_delta (room - card_width) / 2, left, 0.5, "Not in the middle in #{name} at #{width} px"
        assert_equal width >= 1000, words["left"] > translation["right"], "In #{name} at #{width} px"
        assert_operator words["top"], width < 1000 ? :>= : :<, translation["bottom"], "In #{name} at #{width} px"
      end
    end
  end

  test "a page without a word analysis stays narrow with the details" do
    show_details
    visit line_path(lines(:line_without_readings))
    resize_to(1440)

    assert_equal 679, box_of(".line-card")["width"]
  end

  test "title, chapters and verses have the same left edge" do
    @line.update_columns(locus: "VBT 1.1")
    [ true, false ].each do |details|
      show_details details
      visit work_lines_path(@line.work)
      [ 500, 1000, 1440 ].each do |width|
        resize_to(width)
        edges = [ "h1", ".chapter-nav-links", "#line-#{@line.id}" ].map { |part| box_of(part)["left"] }

        assert_equal 1, edges.uniq.size, "Details #{details ? "shown" : "hidden"} at #{width} px: #{edges}"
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

  test "a line of the translation has at most about 75 characters" do
    @line.update_columns(translation_en: "Even today my doubt has not ended, supreme Lord. " * 12)
    lines(:line_without_readings).update_columns(translation_en: @line.translation_en)
    show_details
    visit work_lines_path(@line.work)
    [ 720, 1000, 1440, 2560 ].each do |width|
      resize_to(width)
      [ @line, lines(:line_without_readings) ].each do |line|
        characters = @line.translation_en.length / lines_in("#line-#{line.id} .translation-container p").to_f

        assert_operator characters, :<=, 80, "At #{width} px"
        assert_operator characters, :>=, 45, "At #{width} px"
      end
    end
  end

  test "the verse and its words are in the font of the script, and all other text is in Gentium" do
    @line.update_columns(translation_en: "*Śiva*\n\n---\n\nA note")
    show_details
    visit work_lines_path(@line.work)
    fonts = { devanagari: "Sanskrit 2003", iast: "Gentium", sharada: "Satisar Sharada" }

    fonts.each do |script, font|
      choose_script(script)
      assert_verse_in script
      %w[.orig-text .decomp-text\ .token .word-entry-form].each { |part| assert_equal font, font_of("#line-#{@line.id} #{part}"), "#{part} in #{script}" }
      [ "p", "em", "hr ~ p" ].each { |part| assert_equal "Gentium", font_of("#line-#{@line.id} .translation-container #{part}"), "#{part} in #{script}" }
      assert_equal "Gentium", font_of("#line-#{@line.id} .word-meaning")
    end
    loaded = page.evaluate_script("[...document.fonts].filter(font => font.family.includes('Gentium') && font.status === 'loaded').map(font => `${font.style} ${font.weight}`)")
    assert_equal [ "italic 400", "normal 400", "normal 700" ], loaded.sort
  end

  test "with IAST no Devanagari is in the word analysis, also not at an adopted word, which is green" do
    items(:item_with_notes).update_columns(iast: "bheda")
    @line.update_columns(adopted_variants: { "bheda" => "bhāva" })
    show_details
    visit work_lines_path(@line.work)
    choose_script(:iast)

    words = find("#line-#{@line.id} .word-by-word-container")
    adopted = words.find(".adopted-reading", exact_text: "bheda")
    assert_no_match(/\p{Devanagari}/, words.text)
    assert_equal "Adopted: bhāva (from: bheda)", adopted["title"]
    assert_equal "rgba(21, 128, 61, 1)", adopted.find(".word-entry-form").style("color")["color"]
  end

  test "the notes after the translation have a heading and are smaller" do
    @line.update_columns(translation_en: "The *Lord*\n\n---\n\nA note")
    show_details
    visit work_lines_path(@line.work)
    heading, sizes = page.evaluate_script(<<~JS)
      (parts => [getComputedStyle(parts[1], "::before").content, [parts[0], parts[2]].map(part => parseFloat(getComputedStyle(part).fontSize))])(
        document.querySelector("#line-#{@line.id} [data-line-card-target=translation]").children)
    JS

    assert_equal '"Notes"', heading
    assert_operator sizes[1], :<, sizes[0]
  end

  test "the buttons of a verse appear with the pointer and with the keyboard" do
    show_details
    visit work_lines_path(@line.work)
    button = "#line-#{@line.id} [title='Edit translation']"
    assert_no_selector button
    find("#line-#{@line.id}").hover
    assert_selector button

    find("h1").hover
    assert_no_selector button
    page.execute_script("document.querySelector(arguments[0]).focus()", button)
    assert_selector button
  end

  private

  def assert_verse_in(script)
    assert_selector "#line-#{@line.id} .orig-text p", text: @line[Line::SCRIPT_FIELDS[script][:field]]
    page.evaluate_async_script("document.fonts.ready.then(() => arguments[0]())")
  end

  # The left edge and the width of the card in each script
  def places_of_card
    SCRIPTS.keys.to_h do |script|
      choose_script(script)
      assert_verse_in script
      [ script, place_of_card ]
    end
  end

  # The header has no selector in reading mode
  def choose_script_of_reader(script)
    page.execute_script("localStorage.setItem('preferredScript', arguments[0])", script)
    page.refresh
    assert_selector "body.reading-mode"
  end

  def choose_script(script) = find(".script-selector").click_button(SCRIPTS[script])

  def place_of_card
    page.evaluate_script("(box => [box.left, box.width])(document.querySelector('#line-#{@line.id}').getBoundingClientRect())")
  end

  def box_of(selector) = page.evaluate_script("document.querySelector(#{selector.to_json}).getBoundingClientRect().toJSON()")

  # The first font of the list, without quotes
  def font_of(selector)
    page.evaluate_script("getComputedStyle(document.querySelector(#{selector.to_json})).fontFamily").split(",").first.delete('"')
  end

  def lines_in(selector)
    page.evaluate_script(<<~JS)
      (part => {
        const range = document.createRange(), tops = new Set()
        const texts = document.createTreeWalker(part, NodeFilter.SHOW_TEXT)
        while (texts.nextNode()) {
          range.selectNodeContents(texts.currentNode)
          for (const box of range.getClientRects()) tops.add(Math.round(box.top))
        }
        return tops.size
      })(document.querySelector(#{selector.to_json}))
    JS
  end
end
