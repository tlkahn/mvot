module ReadingsHelper
  # Generate a consistent color class for each lemma based on its position in the unique lemmas list
  def lemma_highlight_color_class(lemma_text, all_unique_lemmas)
    index = all_unique_lemmas.index(lemma_text) || 0
    "lemma-color-#{index % 12}"
  end

  # Render IAST text with highlighted lemmas matching readings
  def render_iast_with_lemma_highlights(line, readings)
    return line.iast if line.iast.blank? || readings.empty?

    # Build a map of lemma_text to color class
    unique_lemmas = readings.map(&:lemma_text).uniq
    lemma_color_classes = {}
    unique_lemmas.each do |lemma|
      lemma_color_classes[lemma] = lemma_highlight_color_class(lemma, unique_lemmas)
    end

    text = line.iast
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

    # Sort highlights by start position (descending) so we can apply them back-to-front
    # This prevents earlier insertions from affecting later positions
    highlights.sort_by! { |h| -h[0] }

    result = text.dup
    highlights.each do |start_pos, end_pos, color_class|
      original_text = result[start_pos...end_pos]
      result[start_pos...end_pos] = "<span class=\"lemma-highlight #{color_class}\">#{original_text}</span>"
    end

    result.html_safe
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
end
