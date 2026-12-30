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

  private

  # Elements: path => selectors. The background is what is visible behind the text, also if it belongs to a parent.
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
          let behind = element
          while (behind.parentElement && rgba(getComputedStyle(behind).backgroundColor)[3] === 0) behind = behind.parentElement
          const background = rgba(getComputedStyle(behind).backgroundColor).slice(0, 3)
          const text = rgba(getComputedStyle(element).color).slice(0, 3)
          const [dark, bright] = [light(background), light(text)].sort((a, b) => a - b)
          return { background, text, contrast: bright / dark }
        })(this)
      JS
    end
  end
end
