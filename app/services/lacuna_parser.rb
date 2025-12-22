# Service to parse lacuna notes from critical apparatus text
#
# Supports the following formats:
# 1. "1.14c-1.15b (IM127): lac." - entire verse range missing
# 2. "1.4d post †kiṃ vā śa…† (S999): lac." - single corrupt text with position modifier
# 3. "1.11a †ttvato†, c †rā devo†, d †śakti† (S999): lac." - multiple pada-specific corrupt texts
# 4. "1.5a (K1): lac." - simple single locus
class LacunaParser
  # Main pattern for lacuna notes
  # Structure: <locus_info> (<siglum>): lac.
  #
  # locus_info can be:
  #   - verse.pada range (e.g., 1.14c-1.15b)
  #   - verse.pada with optional position modifier and corrupt text
  #   - verse.pada with multiple pada-specific corrupt texts
  LAC_PATTERN = /^
    (                                           # Group 1: locus_info
      [\d.]+[a-z]*                              # Start locus: verse.pada (e.g., 1.14c)
      (?:-[\d.]*[a-z]+)?                        # Optional end locus: -1.15b or -d
      (?:                                       # Optional corrupt text section
        \s+
        (?:post\s+|ante\s+|ad\s+)?              # Optional position modifier
        †[^†]+†                                 # First corrupt text in daggers
      )?
      (?:,\s*[a-z]+\s*†[^†]+†)*                 # Additional pada-specific corrupt texts
    )
    \s*
    \(([^)]+)\)                                 # Group 2: siglum in parentheses
    :\s*lac\.?                                  # lac. marker
  $/ix

  class << self
    # Parse a single lacuna note
    # @param note_text [String] The note text to parse
    # @return [Hash, nil] Parsed lacuna data or nil if not a lacuna note
    def parse(note_text)
      return nil if note_text.blank?

      note_text = note_text.strip
      match = note_text.match(LAC_PATTERN)
      return nil unless match

      locus_info = match[1].strip
      siglum = match[2].strip

      # Parse the locus info
      start_locus, end_locus = parse_locus_range(locus_info)
      position_modifier = parse_position_modifier(locus_info)
      corrupt_segments = parse_corrupt_segments(locus_info)

      {
        start_locus: start_locus,
        end_locus: end_locus,
        position_modifier: position_modifier,
        corrupt_segments: corrupt_segments,
        siglum: siglum,
        raw_note: note_text,
        note_fingerprint: generate_fingerprint(note_text)
      }
    end

    # Parse all lacuna notes from a block of text
    # @param text [String] The text containing potential lacuna notes
    # @return [Array<Hash>] Array of parsed lacuna data
    def parse_all(text)
      return [] if text.blank?

      results = []
      text.each_line do |line|
        parsed = parse(line.strip)
        results << parsed if parsed
      end
      results
    end

    private

    # Parse locus range from locus_info string
    # @param locus_info [String] The locus info portion
    # @return [Array<String, String>] [start_locus, end_locus]
    def parse_locus_range(locus_info)
      # First, extract just the locus part (before any position modifier or corrupt text)
      # Match: "1.14c-1.15b" or "1.14c" or "1.3a-d"
      locus_match = locus_info.match(/^([\d.]+[a-z]*)(?:-([\d.]*[a-z]+))?/)
      return [ nil, nil ] unless locus_match

      start_locus = locus_match[1]
      end_locus = locus_match[2]

      [ start_locus, end_locus ]
    end

    # Parse position modifier (post, ante, ad) from locus_info
    # @param locus_info [String] The locus info portion
    # @return [String, nil] The position modifier or nil
    def parse_position_modifier(locus_info)
      match = locus_info.match(/\s+(post|ante|ad)\s+†/i)
      match ? match[1].downcase : nil
    end

    # Parse corrupt text segments from locus_info
    # @param locus_info [String] The locus info portion
    # @return [Array<Hash>] Array of {pada:, text:} hashes
    def parse_corrupt_segments(locus_info)
      segments = []

      # First corrupt text (may have position modifier before it)
      # Match: "post †text†" or just "†text†"
      first_match = locus_info.match(/(?:post\s+|ante\s+|ad\s+)?†([^†]+)†/)
      if first_match
        segments << { pada: nil, text: first_match[1] }
      end

      # Additional pada-specific corrupt texts
      # Match: ", c †text†" or ", d †text†"
      additional_matches = locus_info.scan(/,\s*([a-z]+)\s*†([^†]+)†/i)
      additional_matches.each do |pada, text|
        segments << { pada: pada, text: text }
      end

      segments
    end

    # Generate SHA256 fingerprint for a note
    # @param note_text [String] The note text
    # @return [String] Hex-encoded SHA256 digest
    def generate_fingerprint(note_text)
      Digest::SHA256.hexdigest(note_text)
    end
  end
end
