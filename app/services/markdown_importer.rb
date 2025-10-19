class MarkdownImporter
  attr_reader :markdown_text, :logs

  def initialize(markdown_text)
    @markdown_text = markdown_text
    @logs = []
  end

  def run(dry_run: false)
    items = parse_markdown
    log_info "Parsed #{items.count} items from markdown"

    if items.empty?
      log_warn "No items found in markdown"
      return { total_lines: 0, works_count: 0, preview: [], logs: @logs }
    end

    attach_anchors!(items)

    by_work = items.group_by { |item| item[:work_name] }
    log_info "Grouped into #{by_work.keys.count} works: #{by_work.keys.join(', ')}"

    result = if dry_run
      preview_items(by_work)
    else
      import_to_database(by_work)
    end

    result.merge(logs: @logs)
  end

  private

  def log_info(message)
    @logs << { level: :info, message: message }
    Rails.logger.info message
  end

  def log_warn(message)
    @logs << { level: :warn, message: message }
    Rails.logger.warn message
  end

  def parse_markdown
    items = []
    lines = @markdown_text.lines

    current_work = nil
    current_section = nil
    block_id = 0

    log_info "Parsing markdown with #{lines.count} total lines"

    lines.each do |line|
      line = line.strip
      next if line.empty?

      # Skip YAML frontmatter
      next if line.start_with?("---")

      # Skip single # and ## headers, only match exactly ###
      next if line.match?(/^#\s+/) || line.match?(/^##\s+/)

      # Parse header: ### Work Name, Section Title (exactly 3 hashes)
      if line =~ /^###\s+(.+)$/
        block_id += 1
        header_text = $1.strip
        parts = header_text.split(",", 2).map(&:strip)
        current_work = parts[0]
        current_section = parts[1] if parts.length > 1
        log_info "Found header: work=#{current_work}, section=#{current_section}"
        next
      end

      next if current_work.nil?

      # Parse line with optional locus
      # Format: "text // locus.reference" or just "text"
      if line.include?("//")
        text, locus = line.split("//", 2).map(&:strip)
      else
        text = line
        locus = nil
      end

      items << {
        work_name: current_work,
        section_title: current_section,
        text: text,
        locus: locus,
        block_id: block_id
      }
    end

    log_info "Parsed #{items.count} items"
    items
  end

  def attach_anchors!(items)
    # Group by block_id to process anchors within each section
    items.group_by { |item| item[:block_id] }.each do |_, block_items|
      gap_items = []
      prev_locus = nil

      block_items.each_with_index do |item, idx|
        if item[:locus].present?
          # Found a locus marker - process any accumulated gap
          if gap_items.any?
            next_locus = item[:locus]
            gap_items.each_with_index do |gap_item, gap_idx|
              gap_item[:anchor] = {
                prev: prev_locus,
                next: next_locus,
                gap_index: gap_idx + 1,
                gap_count: gap_items.length
              }
            end
            gap_items = []
          end
          prev_locus = item[:locus]
        else
          # No locus - add to gap
          gap_items << item
        end
      end

      # Handle trailing gap items (no next locus)
      if gap_items.any?
        gap_items.each_with_index do |gap_item, gap_idx|
          gap_item[:anchor] = {
            prev: prev_locus,
            next: nil,
            gap_index: gap_idx + 1,
            gap_count: gap_items.length
          }
        end
      end
    end
  end

  def preview_items(by_work)
    preview = []
    total_lines = 0

    by_work.each do |work_name, items|
      work_preview = { work_name: work_name, lines: [] }

      items.each_with_index do |item, idx|
        anchor_display = if item[:anchor]
          a = item[:anchor]
          "between #{a[:prev] || '∅'}–#{a[:next] || '∅'} [#{a[:gap_index]}/#{a[:gap_count]}]"
        else
          nil
        end

        work_preview[:lines] << {
          seq: idx + 1,
          section: item[:section_title],
          locus: item[:locus],
          anchor: anchor_display,
          text: item[:text].truncate(80)
        }
        total_lines += 1
      end

      preview << work_preview
    end

    { preview: preview, total_lines: total_lines, works_count: by_work.keys.length }
  end

  def import_to_database(by_work)
    total_inserted = 0
    works_count = 0

    ActiveRecord::Base.transaction do
      by_work.each do |work_name, items|
        work = find_or_create_work(work_name)
        works_count += 1

        items.each_with_index do |item, idx|
          next if line_exists?(work, item[:locus], item[:text])

          meta = {
            section: item[:section_title],
            seq: idx + 1,
            script: "Devanagari"
          }
          meta[:anchor] = item[:anchor] if item[:anchor].present?

          work.lines.create!(
            locus: item[:locus],
            raw_line: item[:text],
            meta: meta
          )
          total_inserted += 1
        end
      end
    end

    { total_lines: total_inserted, works_count: works_count }
  end

  def find_or_create_work(work_name)
    slug = work_name.parameterize
    Work.find_or_create_by!(slug: slug) do |work|
      work.name = work_name
    end
  end

  def line_exists?(work, locus, text)
    work.lines.exists?(locus: locus, raw_line: text)
  end
end
