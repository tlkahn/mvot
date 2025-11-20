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

    # Group readings by their lemma text for easier lookup
    readings_by_lemma = readings.group_by(&:lemma_text)

    result = line.iast.dup

    # Process each reading and highlight its lemma in the IAST text
    readings_by_lemma.each do |lemma_text, lemma_readings|
      # Parse the lemma_text (which may contain multiple words like "sārāt sāra")
      lemma_words = lemma_text.split(/\s+/)

      # For each reading with this lemma, find and highlight the occurrence
      lemma_readings.each do |reading|
        occurrence = reading.lemma_occurrence || 0

        # Find all occurrences of the first lemma word in the result
        # We'll use the first word to locate the lemma phrase
        first_word = lemma_words.first
        next if first_word.blank?

        # Find the nth occurrence (0-indexed)
        current_occurrence = 0
        result.gsub!(/#{Regexp.escape(first_word)}\S*/) do |match|
          if current_occurrence == occurrence
            # Found the right occurrence - now try to match the full lemma phrase
            match_start = Regexp.last_match.begin(0)

            # Try to match the full lemma phrase starting from here
            remaining_text = result[match_start..-1]
            full_pattern = lemma_words.map { |w| Regexp.escape(w) }.join('\s+')

            if remaining_text =~ /^(#{full_pattern}\S*)/
              full_match = $1
              current_occurrence += 1
              color_class = lemma_color_classes[lemma_text]
              "<span class=\"lemma-highlight #{color_class}\">#{full_match}</span>"
            else
              # Just highlight the first word if full phrase doesn't match
              current_occurrence += 1
              color_class = lemma_color_classes[lemma_text]
              "<span class=\"lemma-highlight #{color_class}\">#{match}</span>"
            end
          else
            current_occurrence += 1
            match # Don't highlight this occurrence
          end
        end
      end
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
