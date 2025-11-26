# Job to handle long-running LLM-based line analysis in the background
class LineAnalysisJob < ApplicationJob
  queue_as :default

  # Retry on transient errors, but not on analysis failures
  retry_on StandardError, wait: :polynomially_longer, attempts: 3

  def perform(line_id, force: false)
    line = Line.includes(originals: :items).find(line_id)

    Rails.logger.info "=== LineAnalysisJob started for Line #{line_id} ==="
    Rails.logger.info "Force re-analyze: #{force}"

    if force || !line.originals.exists?
      if force
        Rails.logger.info "Force re-analysis: destroying existing originals and items"
        line.originals.destroy_all
      end

      Rails.logger.info "Calling analyze_and_ingest! (includes item script population)"
      line.analyze_and_ingest!   # populate originals/items from remote, then populate item scripts

      Rails.logger.info "Calling populate_missing_scripts! for line-level fields"
      line.populate_missing_scripts!  # populate line-level IAST and Sharada fields

      Rails.logger.info "Reloading line with associations..."
      # Re-fetch from database with associations to get freshly populated script fields (iast, sharada)
      # since populate_item_scripts! uses update_column which bypasses in-memory objects
      line = Line.includes(originals: :items).find(line_id)
      Rails.logger.info "After reload: line.iast=#{line.iast.inspect}, line.sharada=#{line.sharada.inspect}"
    end

    Rails.logger.info "=== LineAnalysisJob completed for line #{line_id} ==="

    # Broadcast the update via Turbo Stream to update the UI
    broadcast_line_update(line)
  rescue StandardError => e
    Rails.logger.error "LineAnalysisJob failed for line #{line_id}: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")

    # Broadcast error state to UI
    broadcast_line_error(line_id, e.message)

    raise # Re-raise to trigger retry logic
  end

  private

  def broadcast_line_update(line)
    # Render the partial with instance variables using ApplicationController's renderer
    # This ensures @readings_counts is available in the partial context
    html = ApplicationController.render(
      partial: "lines/line_card",
      locals: { line: line },
      assigns: { readings_counts: { line.id => line.readings.count } }
    )

    # Broadcast to the line's stream
    Turbo::StreamsChannel.broadcast_replace_to(
      "line_#{line.id}",
      target: "line-#{line.id}",
      html: html
    )
  end

  def broadcast_line_error(line_id, error_message)
    # Broadcast error message to the line's stream
    Turbo::StreamsChannel.broadcast_update_to(
      "line_#{line_id}",
      target: "line-#{line_id}-decomp",
      html: "<div class='error'>Analysis failed: #{ERB::Util.html_escape(error_message)}</div>"
    )
  end
end
