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
end
