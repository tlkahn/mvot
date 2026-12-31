require "test_helper"

class TransliterationServiceTest < ActiveSupport::TestCase
  def answer(body) = Net::HTTPOK.new("1.1", "200", "OK").tap { |response| response.stubs(:body).returns(body.to_json) }

  # Each call opens a connection, and macOS keeps its port for 30 seconds. A long text uses them all up.
  test "waits for a free port" do
    service = TransliterationService.new
    service.expects(:sleep).times(3)
    Net::HTTP.any_instance.stubs(:request)
      .raises(Errno::EADDRNOTAVAIL).then.raises(Errno::EADDRNOTAVAIL).then.returns(answer(transliterated: "किं वा"))
      .then.raises(Errno::EADDRNOTAVAIL).then.returns(answer(status: "ok"))

    assert_equal "किं वा", service.transliterate("kiṃ vā", from: "IAST", to: "Devanagari")
    assert service.healthy?
  end

  test "does not wait forever for a free port, and not at all for a service that is not running" do
    service = TransliterationService.new
    service.expects(:sleep).times(TransliterationService::PORT_WAITS)
    Net::HTTP.any_instance.stubs(:request).raises(Errno::EADDRNOTAVAIL)
    assert_raises(TransliterationService::TransliterationError) { service.detect_script("kiṃ vā") }

    Net::HTTP.any_instance.stubs(:request).raises(Errno::ECONNREFUSED)
    assert_not service.healthy?
  end
end
