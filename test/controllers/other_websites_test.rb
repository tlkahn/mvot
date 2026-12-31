require "test_helper"
require "open3"

# mvot has no sign-in, so any website open in a browser on this Mac could use it in the background.
class OtherWebsitesTest < ActionDispatch::IntegrationTest
  # A page on another port of localhost counts as "same-site".
  %w[cross-site same-site].each do |site|
    test "a #{site} request cannot start a paid analysis" do
      SanskritAnalyzer.any_instance.expects(:analyze).never

      get analyze_sanskrit_fragments_path(paragraphs: [ "अपूर्वं" ]), headers: { "Sec-Fetch-Site" => site }

      assert_response :forbidden
    end
  end

  test "an API key does not open the door for other websites" do
    ENV["SANSKRIT_API_KEY"] = "key"
    SanskritAnalyzer.any_instance.expects(:analyze).never

    post analyze_sanskrit_fragments_path, params: { paragraphs: [ "अपूर्वं" ] },
      headers: { "X-API-Key" => "key", "Sec-Fetch-Site" => "cross-site" }

    assert_response :forbidden
  ensure
    ENV.delete("SANSKRIT_API_KEY")
  end

  test "mvot itself, a typed address and clients that are not browsers get through" do
    [ "same-origin", "none", nil ].each do |site|
      get works_path, headers: { "Sec-Fetch-Site" => site }.compact
      assert_response :success, site.inspect
    end
  end

  test "files, the health check and unknown addresses are guarded too" do
    [ "/icon.png", "/up", "/no/such/page" ].each do |path|
      get path, headers: { "Sec-Fetch-Site" => "cross-site" }
      assert_response :forbidden, path
    end
  end

  test "the guard comes before every other check" do
    ActionController::Base.allow_forgery_protection = true

    patch work_path(works(:one)), params: { work: { name: "evil" } }, headers: { "Sec-Fetch-Site" => "cross-site" }

    assert_response :forbidden
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  # Old browsers do not send Sec-Fetch-Site, and no browser sends it to an address like http://0.0.0.0:3000.
  test "a browser that does not say where a request comes from is refused" do
    browser = { "User-Agent" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10.15; rv:89.0) Gecko/20100101 Firefox/89.0" }

    get works_path, headers: browser
    assert_response :forbidden
    assert_match "too old", response.body

    get works_path, headers: browser.merge("Sec-Fetch-Site" => "same-origin")
    assert_response :success
  end

  # Chrome does not send the header for these. Action Cable compares their Origin with the host.
  test "live updates are left to Action Cable" do
    get "/cable", headers: { "User-Agent" => "Mozilla/5.0", "Upgrade" => "websocket", "Connection" => "Upgrade" }

    assert_response :not_found
  end

  test "development answers to local host names only" do
    code = 'puts Rails.application.config.hosts.join(" ")'
    output, = Open3.capture2e({ "RAILS_ENV" => "development" }, "bin/rails", "runner", code, chdir: Rails.root.to_s)

    assert_equal "localhost 127.0.0.1", output.lines.last.strip
  end
end
