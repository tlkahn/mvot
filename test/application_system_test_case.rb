require "test_helper"
require "support/stranded_chrome"

# Once, before the test workers start their browsers
StrandedChrome.clean_up

module NewChrome
  # If a page goes away while it is read, Chrome now reports an unknown error. Read the new page then.
  def invalid_element_errors = super + [ Selenium::WebDriver::Error::UnknownError ]

  # Since version 158, Chrome rejects the origin "*" that Capybara 3.40 sends after each test.
  # This is the fix from Capybara's main branch. Remove it when a newer Capybara is released.
  def reset!
    @origin = URI.parse(current_url).then { |url| url.origin if url.is_a?(URI::HTTP) } if @browser
    super
  end

  private

  def execute_cdp(command, params = {})
    return super unless params[:origin] == "*"

    super("Network.clearBrowserCookies")
    super("Storage.clearDataForOrigin", origin: @origin, storageTypes: "local_storage") if @origin
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend NewChrome

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ] do |options|
    # The tests have a mouse, also on a computer without one, such as in CI (2: hover, 4: fine pointer)
    options.add_argument("--blink-settings=primaryHoverType=2,availableHoverTypes=2,primaryPointerType=4,availablePointerTypes=4")
  end

  # All tests share one window. Chrome keeps 50 entries, and when there are more it drops pages that a test goes back to.
  setup { page.driver.browser.execute_cdp("Page.resetNavigationHistory") }

  teardown { page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride") if @resized }

  private

  # Headless Chrome counts the frame of the window, and it has a minimum width. The emulation has neither.
  def resize_to(width)
    @resized = true
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 900, deviceScaleFactor: 1, mobile: false)
  end

  # The width of the window without a scroll bar, which takes room on Linux
  def room = page.evaluate_script("document.documentElement.clientWidth")

  # The buttons of a verse appear when the pointer is on it
  def click_verse_button(name, verse = find(".line-card", match: :first))
    verse.hover
    verse.click_button name
  end

  # The details of the verses, from the next page on
  def show_details(shown = true)
    visit about_path
    page.execute_script("localStorage.setItem('meta-state', arguments[0])", shown ? "visible" : "hidden")
  end

  # The scripts load after the page
  def wait_for_controller(name)
    page.document.synchronize do
      connected = page.evaluate_script("Boolean(window.Stimulus?.controllers.some(({ identifier }) => identifier === arguments[0]))", name)
      raise Capybara::ElementNotFound, "The page is not ready" unless connected
    end
  end

  def keys = page.driver.browser.action
  def point_with_cmd(element) = keys.key_down(:meta).move_to(element.native).key_up(:meta).perform
  def click_with_cmd(element) = keys.key_down(:meta).click(element.native).key_up(:meta).perform

  # From now on, what the page saves with fetch waits for finish_saves. "saves" counts it.
  def hold_saves
    page.execute_script(<<~JS)
      const send = window.fetch
      const gate = new Promise(resolve => { window.finishSaves = resolve })
      window.saves = 0
      window.fetch = async (url, options) => {
        if (options?.method === "PATCH") { window.saves++; await gate }
        return send(url, options)
      }
    JS
  end

  def finish_saves = page.execute_script("finishSaves()")
end
