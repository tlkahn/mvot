class Lacuna < ApplicationRecord
  # Use the Latin plural "lacunae" for table name
  self.table_name = "lacunae"

  # Associations
  belongs_to :line
  belongs_to :manuscript

  has_one :work, through: :line

  # Validations
  validates :start_locus, presence: true
  validates :raw_note, presence: true
  validates :note_fingerprint, presence: true
  validates :last_synced_at, presence: true

  # Scopes
  scope :active, -> { where(stale: false) }
  scope :stale_records, -> { where(stale: true) }
  scope :for_manuscript, ->(manuscript) { where(manuscript: manuscript) }
  scope :for_work, ->(work) { joins(:line).where(lines: { work_id: work.id }) }
  scope :by_locus, -> { order(:start_locus) }

  # Find lacunae that span a given locus (for range queries)
  # A lacuna spans a locus if:
  # - For single-locus lacunae: start_locus matches
  # - For range lacunae: start_locus <= locus <= end_locus
  scope :spanning_locus, ->(locus) {
    where("start_locus = :locus OR (start_locus <= :locus AND end_locus >= :locus)", locus: locus)
  }

  # Check if this is a verse range lacuna (spans multiple padas/verses)
  def range?
    end_locus.present?
  end

  # Whether something between two padas is missing, each as in Line#padas
  def touches?(first, last) = bounds.present? && (bounds.first <=> last) <= 0 && (first <=> bounds.last) <= 0

  # Whether everything between two padas is missing
  def covers?(first, last)
    return false if bounds.nil? || has_corrupt_text? || position_modifier.present?

    (bounds.first <=> first) <= 0 && (last <=> bounds.last) <= 0
  end

  # Check if this lacuna has corrupt text markers (daggers)
  def has_corrupt_text?
    corrupt_segments.present? && corrupt_segments.any?
  end

  # Human-readable locus string
  def locus_display
    if range?
      "#{start_locus}-#{end_locus}"
    else
      start_locus
    end
  end

  # Human-readable description for display
  def description
    parts = []

    # Locus range
    parts << locus_display

    # Position modifier (post, ante, ad)
    parts << position_modifier if position_modifier.present?

    # Corrupt text segments
    if has_corrupt_text?
      corrupt_texts = corrupt_segments.map do |segment|
        pada = segment["pada"]
        text = segment["text"]
        pada.present? ? "#{pada} #{text}" : text
      end
      parts << corrupt_texts.join(", ")
    end

    parts.join(" ")
  end

  # Format for LaTeX D-series footnote
  # Returns: "locus_text] lac. siglum"
  def to_latex_dfootnote
    locus_escaped = locus_display
    siglum = manuscript.siglum
    "#{locus_escaped}] lac. #{siglum}"
  end

  # Mark this record as stale (soft delete)
  def mark_stale!
    update!(stale: true)
  end

  # Reactivate a stale record
  def reactivate!
    update!(stale: false, last_synced_at: Time.current)
  end

  # Class method to mark all records not in the given IDs as stale
  def self.mark_stale_except(ids)
    where.not(id: ids).where(stale: false).update_all(stale: true, updated_at: Time.current)
  end

  # Class method to cleanup old stale records (optional - for maintenance)
  def self.cleanup_stale_older_than(duration)
    stale_records.where("updated_at < ?", duration.ago).delete_all
  end

  # Check if a given locus falls within this lacuna
  # @param locus [String] The locus to check (e.g., "1.4d", "1.14c", "1.4")
  # @return [Boolean] true if the locus is covered by this lacuna
  #
  # When the input locus has no pada (e.g., "1.4"), it represents the entire verse
  # and matches if any pada of that verse falls within the lacuna range.
  def covers_locus?(locus)
    return false if locus.blank?

    parsed_locus = self.class.parse_locus(locus)
    return false unless parsed_locus

    parsed_start = self.class.parse_locus(start_locus)
    return false unless parsed_start

    # If input has no pada, check if any part of the verse overlaps with lacuna
    if parsed_locus[:pada].blank?
      return verse_overlaps_lacuna?(parsed_locus, parsed_start, range? ? self.class.parse_locus(end_locus) : parsed_start)
    end

    if range?
      parsed_end = self.class.parse_locus(end_locus)
      return false unless parsed_end

      self.class.locus_compare(parsed_start, parsed_locus) <= 0 &&
        self.class.locus_compare(parsed_locus, parsed_end) <= 0
    else
      self.class.locus_compare(parsed_start, parsed_locus) == 0
    end
  end

  # Check if a verse (without pada) overlaps with a lacuna range
  # @param verse [Hash] Parsed locus with empty pada
  # @param lac_start [Hash] Parsed lacuna start
  # @param lac_end [Hash] Parsed lacuna end
  # @return [Boolean] true if any pada of the verse falls within the lacuna
  def verse_overlaps_lacuna?(verse, lac_start, lac_end)
    # Verse range: verse.a through verse.z (effectively)
    verse_start = { chapter: verse[:chapter], verse: verse[:verse], pada: "a" }
    verse_end = { chapter: verse[:chapter], verse: verse[:verse], pada: "z" }

    # Check if ranges overlap: verse overlaps lacuna if
    # verse_start <= lac_end AND lac_start <= verse_end
    self.class.locus_compare(verse_start, lac_end) <= 0 &&
      self.class.locus_compare(lac_start, verse_end) <= 0
  end

  # Check if a lemma (identified by text and optional occurrence) falls within corrupt segments
  # @param lemma_text [String] The lemma text to check
  # @param occurrence [Integer, nil] The occurrence number (1-indexed) if lemma appears multiple times
  # @return [Boolean] true if the lemma appears in corrupt segments
  def covers_lemma?(lemma_text, occurrence: nil)
    return false if lemma_text.blank? || corrupt_segments.blank?

    corrupt_segments.any? do |segment|
      text = segment["text"].to_s
      # Check if lemma_text appears in the corrupt text
      text.include?(lemma_text)
    end
  end

  # Check if a locus and optionally a lemma are missing from this manuscript due to lacuna
  # @param locus [String] The locus to check
  # @param lemma_text [String, nil] Optional lemma text
  # @param occurrence [Integer, nil] Optional occurrence number
  # @return [Boolean] true if the content is missing due to this lacuna
  def missing?(locus, lemma_text: nil, occurrence: nil)
    return false unless covers_locus?(locus)

    # If no lemma specified, the entire locus is considered missing
    return true if lemma_text.nil?

    # If lacuna has corrupt segments, check if lemma is in them
    # Otherwise, entire locus is missing
    return true unless has_corrupt_text?

    covers_lemma?(lemma_text, occurrence: occurrence)
  end

  # Class method: Find lacunae that cause a locus to be missing from a manuscript
  # @param manuscript [Manuscript] The manuscript to check
  # @param locus [String] The locus to check
  # @param lemma_text [String, nil] Optional lemma text
  # @param occurrence [Integer, nil] Optional occurrence number
  # @return [ActiveRecord::Relation] Lacunae that affect this locus
  def self.affecting(manuscript:, locus:, lemma_text: nil, occurrence: nil)
    lacunae = active.for_manuscript(manuscript)

    lacunae.select do |lacuna|
      lacuna.missing?(locus, lemma_text: lemma_text, occurrence: occurrence)
    end
  end

  # Class method: Check if a locus is missing from a manuscript due to any lacuna
  # @param manuscript [Manuscript] The manuscript to check
  # @param locus [String] The locus to check
  # @param lemma_text [String, nil] Optional lemma text
  # @param occurrence [Integer, nil] Optional occurrence number
  # @return [Boolean] true if missing
  def self.missing_from?(manuscript:, locus:, lemma_text: nil, occurrence: nil)
    affecting(manuscript: manuscript, locus: locus, lemma_text: lemma_text, occurrence: occurrence).any?
  end

  # Parse a locus string into comparable components
  # @param locus [String] e.g., "1.4d", "1.14c", "2.3a"
  # @return [Hash, nil] { chapter:, verse:, pada: } or nil if invalid
  def self.parse_locus(locus)
    return nil if locus.blank?

    # Match patterns like "1.4d", "1.14c", "2.3", "12.145ab"
    match = locus.match(/^(\d+)\.(\d+)([a-z]*)$/)
    return nil unless match

    {
      chapter: match[1].to_i,
      verse: match[2].to_i,
      pada: match[3].presence || ""
    }
  end

  # Compare two parsed loci
  # @param a [Hash] First parsed locus
  # @param b [Hash] Second parsed locus
  # @return [Integer] -1 if a < b, 0 if a == b, 1 if a > b
  def self.locus_compare(a, b)
    # Compare chapter
    chapter_cmp = a[:chapter] <=> b[:chapter]
    return chapter_cmp unless chapter_cmp == 0

    # Compare verse
    verse_cmp = a[:verse] <=> b[:verse]
    return verse_cmp unless verse_cmp == 0

    # Compare pada (empty string comes before any pada)
    a[:pada] <=> b[:pada]
  end

  private

  # The first and the last missing pada. The end may be only a pada: "1.3a-d"
  def bounds
    first = self.class.parse_locus(start_locus)
    last = end_locus.to_s.match?(/\A[a-z]+\z/) ? first&.merge(pada: end_locus) : self.class.parse_locus(end_locus.presence || start_locus)
    return unless first && last

    [ [ first[:chapter], first[:verse], first[:pada].first.presence || "a" ], [ last[:chapter], last[:verse], last[:pada].last.presence || "z" ] ]
  end
end
