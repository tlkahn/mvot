module ReadingsHelper
  # Allowed URL protocols for skim links
  SAFE_SKIM_PROTOCOLS = %w[skim].freeze

  # Sanitize skim URL to prevent XSS - only allow safe protocols
  # Returns nil for invalid or unsafe URLs, and if the lines of the manuscript are imported: they replace the link
  # Note: We use a simple prefix check instead of URI.parse because skim URLs
  # often contain non-ASCII characters and spaces in file paths which cause
  # URI::InvalidURIError
  def safe_skim_url(reading)
    return nil if reading.manuscript_lines.any?

    url = reading.skim_url
    return nil if url.blank?

    # Simple prefix check for allowed protocols
    # This avoids URI.parse which fails on non-ASCII chars and spaces
    SAFE_SKIM_PROTOCOLS.any? { |protocol| url.start_with?("#{protocol}://") } ? url : nil
  end

  # Generate a consistent color class for each lemma based on its position in the unique lemmas list
  def lemma_highlight_color_class(lemma_text, all_unique_lemmas)
    index = all_unique_lemmas.index(lemma_text) || 0
    "lemma-color-#{index % 12}"
  end

  # Render IAST text with highlighted lemmas matching readings
  # Also replaces adopted variant lemmas with their reading text
  def render_iast_with_lemma_highlights(line, readings)
    return line.iast if line.iast.blank? || readings.empty?

    # Build a map of lemma_text to color class using IAST position order
    unique_lemmas = line.unique_lemmas_by_iast_position
    lemma_color_classes = {}
    unique_lemmas.each do |lemma|
      lemma_color_classes[lemma] = lemma_highlight_color_class(lemma, unique_lemmas)
    end

    text = line.iast

    # Apply adopted variant replacements first
    if line.adopted_variants.present?
      line.adopted_variants.each do |lemma_text, reading_text|
        # Replace the lemma_text with reading_text in the IAST
        # Allow flexible whitespace matching between words in the lemma
        lemma_words = lemma_text.split(/\s+/)
        pattern = lemma_words.map { |w| Regexp.escape(w) }.join('\s*')
        text = text.sub(/#{pattern}/, reading_text)
      end
    end
    highlights = [] # Array of [start_pos, end_pos, color_class]

    # Collect all highlight positions first (before modifying the string)
    readings.each do |reading|
      lemma_text = reading.lemma_text
      lemma_words = lemma_text.split(/\s+/)
      first_word = lemma_words.first
      next if first_word.blank?

      occurrence = reading.lemma_occurrence || 0
      color_class = lemma_color_classes[lemma_text]

      # Find all occurrences of the first lemma word
      current_occurrence = 0
      scan_pos = 0

      while match_data = text.match(/#{Regexp.escape(first_word)}\S*/, scan_pos)
        if current_occurrence == occurrence
          match_start = match_data.begin(0)

          # Try to match the full lemma phrase starting from here
          remaining_text = text[match_start..-1]
          full_pattern = lemma_words.map { |w| Regexp.escape(w) }.join('\s+')

          if remaining_text =~ /^(#{full_pattern}\S*)/
            full_match = $1
            highlights << [ match_start, match_start + full_match.length, color_class ]
          else
            # Just highlight the first word if full phrase doesn't match
            highlights << [ match_start, match_data.end(0), color_class ]
          end
          break
        end

        current_occurrence += 1
        scan_pos = match_data.end(0)
      end
    end

    # Remove duplicate highlights (same start/end positions)
    # Keep the first occurrence of each unique position range
    seen_positions = Set.new
    highlights.reject! do |start_pos, end_pos, _color_class|
      position_key = [ start_pos, end_pos ]
      if seen_positions.include?(position_key)
        true # reject this duplicate
      else
        seen_positions.add(position_key)
        false # keep this one
      end
    end

    # Sort highlights by start position, then by length (longer first for overlaps)
    highlights.sort_by! { |start_pos, end_pos, _| [ start_pos, -(end_pos - start_pos) ] }

    # Resolve overlapping highlights by keeping non-overlapping segments
    # We'll prefer longer highlights over shorter ones when they conflict
    resolved_highlights = []
    highlights.each do |start_pos, end_pos, color_class|
      # Check if this highlight overlaps with any already resolved highlight
      overlaps = resolved_highlights.any? do |res_start, res_end, _|
        # Two ranges overlap if one starts before the other ends
        start_pos < res_end && end_pos > res_start
      end

      unless overlaps
        resolved_highlights << [ start_pos, end_pos, color_class ]
      end
    end

    # Sort resolved highlights by position for building the result
    resolved_highlights.sort_by! { |h| h[0] }

    # Build result string by walking through the text
    result = []
    pos = 0

    resolved_highlights.each do |start_pos, end_pos, color_class|
      # Add text before this highlight (HTML-escaped)
      if pos < start_pos
        result << ERB::Util.html_escape(text[pos...start_pos])
      end

      # Add highlighted text (HTML-escaped within the span)
      highlighted_text = ERB::Util.html_escape(text[start_pos...end_pos])
      result << "<span class=\"lemma-highlight #{color_class}\">#{highlighted_text}</span>"

      pos = end_pos
    end

    # Add any remaining text after the last highlight
    if pos < text.length
      result << ERB::Util.html_escape(text[pos..-1])
    end

    result.join.html_safe
  end

  # Generate a visual diff between lemma and reading text
  # Similar to git diff: deletions shown with strikethrough, additions highlighted
  def text_diff(lemma_text, reading_text)
    return lemma_text if lemma_text == reading_text

    # Use Diff::LCS for character-level diff
    require "diff/lcs"

    lemma_chars = lemma_text.chars
    reading_chars = reading_text.chars

    diffs = Diff::LCS.sdiff(lemma_chars, reading_chars)

    result = []

    diffs.each do |change|
      case change.action
      when "="
        # Unchanged character
        result << content_tag(:span, change.old_element, class: "diff-unchanged")
      when "-"
        # Deleted character (in lemma but not in reading)
        result << content_tag(:span, change.old_element, class: "diff-deleted")
      when "+"
        # Added character (in reading but not in lemma)
        result << content_tag(:span, change.new_element, class: "diff-added")
      when "!"
        # Changed character
        result << content_tag(:span, change.old_element, class: "diff-deleted")
        result << content_tag(:span, change.new_element, class: "diff-added")
      end
    end

    result.join.html_safe
  end

  # Transform PDF coordinates to image/web coordinates
  # PDF has origin at bottom-left, web has origin at top-left
  # Scales from PDF points to image pixels using stored dimensions
  # Returns [x, transformed_y] or nil if data is invalid
  DEFAULT_DPI_SCALE = 150.0 / 72  # Fallback if image dimensions not stored

  def pdf_to_image_coordinates(pdf_link_data)
    return nil if pdf_link_data.blank?

    # Handle JSONB columns that may be strings (fixture loading quirk)
    data = if pdf_link_data.is_a?(String)
      begin
        JSON.parse(pdf_link_data)
      rescue JSON::ParserError
        return nil
      end
    else
      pdf_link_data
    end
    return nil unless data.is_a?(Hash)

    point = data["point"]
    page_height = data["page_height"]

    return nil unless point.is_a?(Array) && point.length == 2 && page_height.present?

    # Calculate scale from stored dimensions, or use default DPI scale
    scale = if data["image_width"] && data["page_width"] && data["page_width"].to_i > 0
      data["image_width"].to_f / data["page_width"].to_i
    else
      DEFAULT_DPI_SCALE
    end

    # Transform Y: web_y = page_height - pdf_y
    transformed_y = page_height.to_i - point[1].to_i
    [ (point[0].to_f * scale).round, (transformed_y * scale).round ]
  end

  # Get the DZI path for a reading's manuscript image
  # Returns sanitized path like "/manuscripts/work/page.dzi" or nil
  def dzi_path(reading)
    return nil if reading.pdf_link.blank?

    # Handle JSONB columns that may be strings (fixture loading quirk)
    pdf_link_data = if reading.pdf_link.is_a?(String)
      begin
        JSON.parse(reading.pdf_link)
      rescue JSON::ParserError
        return nil
      end
    else
      reading.pdf_link
    end
    return nil unless pdf_link_data.is_a?(Hash)

    path = pdf_link_data["dzi_path"]
    return nil if path.blank?

    # Security: block directory traversal and absolute paths
    return nil if path.include?("..") || path.start_with?("/")

    "/manuscripts/#{path}"
  end

  # The pages of a manuscript that hold the verse of a reading, each with the outlines of its lines
  def manuscript_pages(reading)
    reading.manuscript_lines.group_by(&:page).map do |page, lines|
      { number: page.number, url: manuscript_image_path(page.image), rotation: page.rotation, outlines: lines.map(&:outline) }
    end
  end

  def manuscript_image?(reading) = reading.manuscript_lines.any? || dzi_path(reading).present?

  # For the element that contains the button and the modal of the manuscript viewer
  def manuscript_viewer_data(reading)
    pages = manuscript_pages(reading)
    if pages.any?
      # Skim counts the pages from 0
      spot = reading.pdf_link["page"] if reading.pdf_link.is_a?(Hash)
      start = pages.index { |page| page[:number] == spot + 1 } if spot.is_a?(Integer)
      return { controller: "manuscript-viewer", manuscript_viewer_pages_value: pages, manuscript_viewer_start_value: start.to_i }
    end

    x, y = pdf_to_image_coordinates(reading.pdf_link)

    { controller: "manuscript-viewer", manuscript_viewer_dzi_path_value: dzi_path(reading),
      manuscript_viewer_marker_x_value: x, manuscript_viewer_marker_y_value: y }.compact
  end
end
