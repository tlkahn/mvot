require "test_helper"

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

  test "every controller has the guard" do
    Rails.application.eager_load!
    unguarded = ActionController::Base.descendants.select { |controller| controller.name&.match?(/\A(Admin::)?\w+Controller\z/) }
      .reject { |controller| controller == ActionController::Base }
      .reject { |controller| controller._process_action_callbacks.any? { |callback| callback.filter == :refuse_other_websites } }

    assert_empty unguarded
  end
end
