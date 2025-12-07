# Job to handle long-running LLM-based editorial notes generation in the background
class EditorialNotesJob < ApplicationJob
  queue_as :default

  # Retry on transient errors, but not on analysis failures
  retry_on StandardError, wait: :polynomially_longer, attempts: 3

  def perform(reading_id, force: false)
    reading = Reading.find(reading_id)
    line = reading.line

    Rails.logger.info "=== EditorialNotesJob started for Reading #{reading_id} ==="
    Rails.logger.info "Force regenerate: #{force}"

    # Note: GenaiClient requires stream: true to work properly
    notes = reading.generate_editorial_notes_for_variant!(stream: true, force: force)

    if notes
      Rails.logger.info "=== EditorialNotesJob completed for reading #{reading_id} ==="
      Rails.logger.info "Generated #{notes.length} chars of editorial notes"

      # Reload reading to get updated notes
      reading.reload

      # Broadcast success to UI - update the AI button
      broadcast_notes_update(reading)
    else
      Rails.logger.info "=== EditorialNotesJob skipped for reading #{reading_id} (notes already exist) ==="
      broadcast_notes_skipped(reading)
    end
  rescue StandardError => e
    Rails.logger.error "EditorialNotesJob failed for reading #{reading_id}: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")

    # Broadcast error state to UI
    broadcast_notes_error(reading_id, e.message)

    raise # Re-raise to trigger retry logic
  end

  private

  def broadcast_notes_update(reading)
    line = reading.line

    # Get all sibling readings that were updated with the same notes
    sibling_readings = reading.sibling_readings_in_variant.reload

    # Broadcast update to each reading's notes cell
    sibling_readings.each do |sibling|
      notes_html = ApplicationController.render(
        partial: "readings/editorial_notes_entry",
        locals: { reading: sibling, show_siglum: sibling_readings.size > 1 }
      )

      Turbo::StreamsChannel.broadcast_replace_to(
        "line_#{line.id}_readings",
        target: "reading-#{sibling.id}-notes",
        html: notes_html
      )

      Rails.logger.info "Broadcast notes update for reading #{sibling.id}"
    end

    # Also broadcast to update the AI notes button state
    button_html = ApplicationController.render(
      partial: "readings/ai_notes_button",
      locals: { reading: reading }
    )

    Turbo::StreamsChannel.broadcast_replace_to(
      "line_#{line.id}_readings",
      target: "reading-#{reading.id}-ai-btn",
      html: button_html
    )

    Rails.logger.info "Broadcast complete for reading #{reading.id}"
  end

  def broadcast_notes_skipped(reading)
    line = reading.line

    # Render the AI button showing it already has notes
    html = ApplicationController.render(
      partial: "readings/ai_notes_button",
      locals: { reading: reading }
    )

    Turbo::StreamsChannel.broadcast_replace_to(
      "line_#{line.id}_readings",
      target: "reading-#{reading.id}-ai-btn",
      html: html
    )
  end

  def broadcast_notes_error(reading_id, error_message)
    reading = Reading.find_by(id: reading_id)
    return unless reading

    line = reading.line

    # Render the AI button with error state
    html = ApplicationController.render(
      partial: "readings/ai_notes_button",
      locals: { reading: reading, error: error_message }
    )

    Turbo::StreamsChannel.broadcast_replace_to(
      "line_#{line.id}_readings",
      target: "reading-#{reading_id}-ai-btn",
      html: html
    )
  end
end
