require "application_system_test_case"

# The colours follow the theme that is chosen in mvot. macOS decides only as long as none is chosen.
class ThemeTest < ApplicationSystemTestCase
  EASY_TO_READ = 4.5 # contrast, WCAG AA

  setup do
    @reading = readings(:orthographic_variant)
    @readings_page = line_readings_path(@reading.line)
    @reading_page = reading_path(@reading)
  end

  teardown { page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: []) }

  test "a dark macOS does not change the light theme" do
    elements = { @readings_page => [ ".line-header", ".readings-table thead" ],
                 @reading_page => [ ".reading-header", ".reading-section h2", ".btn-secondary" ] }
    light = colours(elements, macos: "light", mvot: "light")

    light.each { |element, colour| assert_operator colour["background"].min, :>, 230, "#{element}: #{colour}" }
    assert_equal light, colours(elements, macos: "dark", mvot: "light")
  end

  test "the dark theme can be read, also if macOS is light" do
    @reading.line.update_columns(iast: nil) # there is a message about it
    elements = { @readings_page => [ ".readings-table thead", ".inline-error-msg" ],
                 @reading_page => [ ".reading-header", ".reading-section h2" ],
                 manuscript_path(@reading.manuscript) => [ ".json-display" ] }
    dark = colours(elements, macos: "light", mvot: "night")

    dark.each { |element, colour| assert_operator colour["contrast"], :>=, EASY_TO_READ, "#{element}: #{colour}" }
    assert_equal dark, colours(elements, macos: "dark", mvot: "night")
  end

  test "code and quotes in a note can be read in the dark theme" do
    @reading.update_columns(editorial_notes: "Some `code`\n\n```\na block\n```\n\n> a quote")
    elements = { @reading_page => [ ".editorial-notes p code", ".editorial-notes pre", ".editorial-notes blockquote" ] }

    colours(elements, macos: "dark", mvot: "night").each do |element, colour|
      assert_operator colour["contrast"], :>=, EASY_TO_READ, "#{element}: #{colour}"
    end
  end

  test "links can be read in the dark theme" do
    @reading.line.update_columns(translation_en: "See [another verse](https://example.com)")
    work = @reading.line.work
    elements = { work_lines_path(work) => [ ".translation-container a" ], work_path(work) => [ ".export-link" ] }

    colours(elements, macos: "dark", mvot: "night").each do |element, colour|
      assert_operator colour["contrast"], :>=, EASY_TO_READ, "#{element}: #{colour}"
    end
  end

  test "the guide of the import page can be read in the dark theme" do
    guide = ".markdown-import-guide"
    elements = { new_admin_markdown_import_path => [ guide, "#{guide}-heading", "#{guide}-list", "#{guide}-list code" ] }
    dark = colours(elements, macos: "dark", mvot: "night")

    assert_operator dark[guide]["background"].max, :<, 50, "the box: #{dark[guide]}"
    dark.each { |element, colour| assert_operator colour["contrast"], :>=, EASY_TO_READ, "#{element}: #{colour}" }
  end

  test "a link that looks like a button keeps its colour" do
    elements = { translation_works_path => [ "a.btn-primary" ] }

    %w[light night].each do |theme|
      assert_equal [ 255, 255, 255 ], colours(elements, macos: "light", mvot: theme)["a.btn-primary"]["text"], theme
    end
  end

  test "the marked words of a manuscript can be read in both themes" do
    @reading.line.update_columns(iast: "#{@reading.lemma_text} iti")
    witness = { witness: @reading.manuscript.siglum }
    elements = { line_readings_path(@reading.line, **witness) => [ ".witness-word", ".witness-verse", ".witness-tip", ".witness-picker" ] }

    %w[light night].each do |theme|
      colours(elements, macos: "light", mvot: theme).each do |element, colour|
        assert_operator colour["contrast"], :>=, EASY_TO_READ, "#{theme}, #{element}: #{colour}"
      end
      mark, verse = colours({ elements.keys.first => [ ".witness-word", ".witness-verse" ] }, macos: "light", mvot: theme).values
      assert_not_equal verse["background"], mark["background"], theme
    end
  end

  private

  # Elements: path => selectors. The background is what is visible behind the text, also through a translucent one.
  def colours(elements, macos:, mvot:)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: macos } ])
    visit about_path
    page.execute_script("localStorage.setItem('theme', arguments[0])", mvot)

    elements.each_with_object({}) do |(path, selectors), found|
      visit path
      selectors.each { |selector| found[selector] = first(selector, visible: :all).evaluate_script(<<~JS) }
        (element => {
          const rgba = colour => colour.match(/[\\d.]+/g).map(Number)
          const light = colour => {
            const [r, g, b] = colour.map(value => value / 255).map(v => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)
            return 0.2126 * r + 0.7152 * g + 0.0722 * b + 0.05
          }
          const layers = []
          for (let behind = element; behind; behind = behind.parentElement) {
            const [r, g, b, alpha = 1] = rgba(getComputedStyle(behind).backgroundColor)
            layers.unshift({ colour: [r, g, b], alpha })
            if (alpha === 1) break
          }
          const background = layers.reduce((below, { colour, alpha }) => colour.map((v, i) => v * alpha + below[i] * (1 - alpha)), [255, 255, 255])
          const text = rgba(getComputedStyle(element).color).slice(0, 3)
          const [dark, bright] = [light(background), light(text)].sort((a, b) => a - b)
          return { background, text, contrast: bright / dark }
        })(this)
      JS
    end
  end
end
