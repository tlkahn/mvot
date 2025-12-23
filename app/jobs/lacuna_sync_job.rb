# Job to sync Lacuna records from Line.translation_en text
#
# This job parses lacuna notes from the translation_en field of lines.
# The translation_en field uses markdown format with sections split by "---":
# - First section: English translation
# - Remaining sections: Critical apparatus notes (including lacuna notes)
#
# Features:
# - Creates new Lacuna records for new lacuna notes
# - Reactivates stale records when notes reappear
# - Marks records as stale when notes are removed from source
# - Skips notes with unknown manuscript sigla
# - Can be scoped to a specific work
#
# Usage:
#   LacunaSyncJob.perform_now                    # Sync all works
#   LacunaSyncJob.perform_now(work_id: 123)      # Sync specific work
#   LacunaSyncJob.perform_later                  # Queue for background processing
class LacunaSyncJob < ApplicationJob
  queue_as :default

  def perform(work_id: nil)
    Rails.logger.info "=== LacunaSyncJob started ==="
    Rails.logger.info "Scope: #{work_id ? "Work #{work_id}" : "All works"}"

    # Track synced IDs to mark others as stale
    synced_ids = []

    # Scope lines based on work_id
    scope = build_scope(work_id)

    scope.find_each do |line|
      synced_ids.concat(process_line(line))
    end

    # Mark lacunae not in synced_ids as stale
    mark_stale_records(synced_ids, work_id)

    Rails.logger.info "=== LacunaSyncJob completed ==="
    Rails.logger.info "Synced #{synced_ids.size} lacuna records"
  end

  private

  # Build the line scope based on work_id
  # Queries lines with translation_en containing "---" (indicating apparatus sections)
  def build_scope(work_id)
    scope = Line.where("translation_en LIKE ?", "%---%")

    if work_id.present?
      scope = scope.where(work_id: work_id)
    end

    scope.includes(:work)
  end

  # Process a single line's translation_en for lacuna notes
  # @param line [Line] The line to process
  # @return [Array<Integer>] IDs of synced Lacuna records
  def process_line(line)
    synced_ids = []
    apparatus_text = extract_apparatus_text(line.translation_en)
    return synced_ids if apparatus_text.blank?

    # Parse all lacuna notes from the apparatus sections
    parsed_notes = LacunaParser.parse_all(apparatus_text)

    parsed_notes.each do |parsed|
      lacuna = sync_lacuna(line, parsed)
      synced_ids << lacuna.id if lacuna
    end

    synced_ids
  end

  # Extract critical apparatus text from translation_en
  # The field is split by "---": first section is translation, rest are apparatus
  # @param translation_en [String] The translation_en field content
  # @return [String] The apparatus sections joined together
  def extract_apparatus_text(translation_en)
    return "" if translation_en.blank?

    sections = translation_en.split(/^---+$/m)
    return "" if sections.size <= 1

    # Skip first section (English translation), join remaining sections
    sections[1..].map(&:strip).reject(&:blank?).join("\n")
  end

  # Sync a single parsed lacuna note to a Lacuna record
  # @param line [Line] The line containing the note
  # @param parsed [Hash] The parsed lacuna data
  # @return [Lacuna, nil] The synced Lacuna record, or nil if skipped
  def sync_lacuna(line, parsed)
    manuscript = find_manuscript(line.work, parsed[:siglum])

    unless manuscript
      Rails.logger.warn "LacunaSyncJob: Unknown siglum '#{parsed[:siglum]}' for work #{line.work.id}, skipping"
      return nil
    end

    # Find or create the lacuna record
    lacuna = Lacuna.find_or_initialize_by(
      line: line,
      manuscript: manuscript,
      note_fingerprint: parsed[:note_fingerprint]
    )

    lacuna.assign_attributes(
      start_locus: parsed[:start_locus],
      end_locus: parsed[:end_locus],
      position_modifier: parsed[:position_modifier],
      corrupt_segments: parsed[:corrupt_segments],
      raw_note: parsed[:raw_note],
      stale: false,
      last_synced_at: Time.current
    )

    lacuna.save!
    lacuna
  rescue ActiveRecord::RecordInvalid => e
    Rails.logger.error "LacunaSyncJob: Failed to save lacuna for line #{line.id}: #{e.message}"
    nil
  end

  # Find a manuscript by siglum within a work
  # @param work [Work] The work to search within
  # @param siglum [String] The siglum to find
  # @return [Manuscript, nil] The found manuscript, or nil
  def find_manuscript(work, siglum)
    return nil if siglum.blank?

    # Try exact match first
    manuscript = work.manuscripts.find { |ms| ms.siglum == siglum }
    return manuscript if manuscript

    # Try case-insensitive match
    siglum_downcase = siglum.downcase
    work.manuscripts.find { |ms| ms.siglum&.downcase == siglum_downcase }
  end

  # Mark lacunae not in synced_ids as stale
  # @param synced_ids [Array<Integer>] IDs of successfully synced records
  # @param work_id [Integer, nil] The work_id to scope to, or nil for all
  def mark_stale_records(synced_ids, work_id)
    scope = Lacuna.where(stale: false)

    if work_id.present?
      scope = scope.for_work(Work.find(work_id))
    end

    if synced_ids.any?
      scope = scope.where.not(id: synced_ids)
    end

    count = scope.update_all(stale: true, updated_at: Time.current)
    Rails.logger.info "Marked #{count} lacuna records as stale" if count > 0
  end
end
