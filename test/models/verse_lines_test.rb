require "test_helper"

class VerseLinesTest < ActiveSupport::TestCase
  test "each half of a verse is a line, with dandas in Devanagari and Sharada, and without signs in IAST" do
    assert_equal [ "किं रूपं ।", "देव ॥" ], VerseLines.of("किं रूपं / देव", "devanagari")
    assert_equal [ "𑆑𑆴𑆁 𑇅", "𑆢𑆼𑆮 𑇆" ], VerseLines.of("𑆑𑆴𑆁 / 𑆢𑆼𑆮", "sharada")
    assert_equal [ "kiṃ rūpaṃ", "deva" ], VerseLines.of("kiṃ rūpaṃ / deva", "iast")
    assert_equal [ "एक ।", "द्वि ।", "त्रि ॥" ], VerseLines.of("एक | द्वि / त्रि /", "devanagari")
  end

  test "a text is divided at its own dandas, which stay as they are, and the number of the verse stays on its line" do
    assert_equal [ "एक ।", "द्वि ॥ १ ॥" ], VerseLines.of("एक । द्वि ॥ १ ॥", "devanagari")
    assert_equal [ "𑆑𑆴𑆁 𑇅", "𑆢𑆼𑆮 𑇆 𑇑 𑇆" ], VerseLines.of("𑆑𑆴𑆁 𑇅 𑆢𑆼𑆮 𑇆 𑇑 𑇆", "sharada")
    assert_equal [ "eka", "dvi 1" ], VerseLines.of("eka | dvi || 1 ||", "iast")
    assert_equal [ "एक।", "द्वि ॥" ], VerseLines.of("एक। द्वि", "devanagari")
    assert_equal [ "एक ।" ], VerseLines.of("एक ।", "devanagari")
  end

  test "a sign inside a word does not divide the text, but a full stop that stands alone does" do
    assert_equal [ "निष्।कृत्य एव ।", "देव ॥" ], VerseLines.of("निष्।कृत्य एव / देव", "devanagari")
    assert_equal [ "bhūyo.anyaj jñātavyam" ], VerseLines.of("bhūyo.anyaj jñātavyam", "iast")
    assert_equal [ "a/b", "deva. eva" ], VerseLines.of("a/b / deva. eva", "iast")
    assert_equal [ "caret", "deva" ], VerseLines.of("caret . deva .", "iast")
  end

  test "only a verse gets a double danda, not a commentary, whose parts are many or long" do
    long = "क" * 101
    assert_equal [ "#{long} ।", "देव" ], VerseLines.of("#{long} / देव", "devanagari")
    assert_equal [ "एक ।", "द्वि ।", "त्रि ।", "चतुर् ।" ], VerseLines.of("एक / द्वि / त्रि / चतुर् /", "devanagari")
    assert_equal [ "#{long[1..]} ।", "देव ॥" ], VerseLines.of("#{long[1..]} / देव", "devanagari")
  end

  test "a text without a sign stays as it is" do
    assert_equal [ "धृतराष्ट्र उवाच" ], VerseLines.of("धृतराष्ट्र उवाच", "devanagari")
    assert_equal [ "𑆑𑆴𑆁" ], VerseLines.of("𑆑𑆴𑆁", "sharada")
    assert_equal [], VerseLines.of(nil, "iast")
    assert_equal [], VerseLines.of(" ", "devanagari")
  end
end
