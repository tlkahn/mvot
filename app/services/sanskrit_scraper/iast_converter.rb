# frozen_string_literal: true

module SanskritScraper
  # Utility for converting IAST (International Alphabet of Sanskrit Transliteration) to ASCII
  class IastConverter
    IAST_ASCII_MAP = {
      "ā" => "a", "Ā" => "A",
      "ī" => "i", "Ī" => "I",
      "ū" => "u", "Ū" => "U",
      "ṛ" => "ri", "Ṛ" => "RI",
      "ṝ" => "rr", "Ṝ" => "RR",
      "ḷ" => "l", "Ḷ" => "L",
      "ḹ" => "ll", "Ḹ" => "LL",
      "ē" => "e", "Ē" => "E",
      "ō" => "o", "Ō" => "O",
      "ṃ" => "m", "Ṃ" => "M",
      "ṁ" => "m", "Ṁ" => "m",
      "ḥ" => "h", "Ḥ" => "H",
      "ṅ" => "n", "Ṅ" => "N",
      "ñ" => "n", "Ñ" => "N",
      "ṭ" => "t", "Ṭ" => "T",
      "ḍ" => "d", "Ḍ" => "D",
      "ṇ" => "n", "Ṇ" => "N",
      "ś" => "sh", "Ś" => "Sh",
      "ṣ" => "sh", "Ṣ" => "Sh",
      "ḻ" => "l", "Ḻ" => "L"
    }.freeze

    def self.to_ascii(str)
      str.gsub(/[#{Regexp.escape(IAST_ASCII_MAP.keys.join)}]/) { |c| IAST_ASCII_MAP[c] }
    end
  end
end
