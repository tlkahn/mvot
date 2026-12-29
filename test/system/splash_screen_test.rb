require "application_system_test_case"

# The first page of the desktop window. The app reads it from src-tauri/ui, so Rails does not serve it.
class SplashScreenTest < ApplicationSystemTestCase
  TAURI = Rails.root.join("src-tauri")
  POLICY = JSON.parse(TAURI.join("tauri.conf.json").read).dig("app", "security", "csp")

  def self.server
    @server ||= Capybara::Server.new(Rack::Files.new(TAURI.join("ui").to_s, { "content-security-policy" => POLICY })).boot
  end

  setup { @page = "http://#{self.class.server.host}:#{self.class.server.port}/index.html" }

  teardown { page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride") }

  test "shows the name and that mvot is starting" do
    visit @page

    assert_selector "h1", exact_text: "mvot"
    assert_selector "[role=status]", exact_text: "Starting …"
  end

  test "the picture fills the window and the text stays inside, in small and large windows" do
    [ [ 1280, 900 ], [ 500, 600 ], [ 1920, 1080 ] ].each do |width, height|
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: height, deviceScaleFactor: 1, mobile: false)
      visit @page
      size = "at #{width} x #{height}"

      picture = page.evaluate_script(<<~JS)
        (img => ({ loaded: img.complete && img.naturalWidth > 0, fit: getComputedStyle(img).objectFit }))(document.querySelector("img"))
      JS
      assert_equal({ "loaded" => true, "fit" => "cover" }, picture, size)
      assert_equal [ 0, 0, width, height ], edges("img"), size
      %w[h1 [role=status]].each do |text|
        left, top, right, bottom = edges(text)
        assert left > 0 && top > 0 && right < width && bottom < height, "#{text} is not inside #{size}"
      end
      assert_equal [ width, height ], page.evaluate_script("(e => [e.clientWidth, e.clientHeight])(document.documentElement)"), "Scroll bars #{size}"
    end
  end

  test "the reason of a failed start replaces the splash screen" do
    show_error = TAURI.join("src/main.rs").read[/window\.eval\(format!\(\s*"(.+?)"/, 1]
    reason = "Port 47315 is used by another program.\nDetails: /mvot/log/desktop.log"
    visit @page
    page.execute_script(show_error.sub("{}") { reason.to_json })

    assert_equal reason, find("body").text
    assert_no_selector "img", visible: :all
    pictures = page.evaluate_script("[document.documentElement, document.body].map(e => getComputedStyle(e).backgroundImage)")
    assert_equal %w[none none], pictures
  end

  private

  def edges(selector)
    page.evaluate_script("(r => [r.left, r.top, r.right, r.bottom])(document.querySelector(#{selector.to_json}).getBoundingClientRect())")
  end
end
