module VersionsHelper
  # The page of a record. Segments and translations have none, so theirs is the verse
  def record_path(record)
    record.is_a?(Original) || record.is_a?(Translation) ? line_path(record.line) : polymorphic_path(record)
  end

  def render_character_diff(before_text, after_text)
    return content_tag(:span, "(no change)", class: "diff-unchanged") if before_text == after_text
    return content_tag(:span, "(empty)", class: "diff-unchanged") if before_text.blank? && after_text.blank?

    before_text ||= ""
    after_text ||= ""

    require "diff/lcs"

    before_chars = before_text.to_s.chars
    after_chars = after_text.to_s.chars

    diffs = Diff::LCS.sdiff(before_chars, after_chars)

    result = []

    diffs.each do |change|
      case change.action
      when "="
        result << content_tag(:span, change.old_element, class: "diff-unchanged")
      when "-"
        result << content_tag(:span, change.old_element, class: "diff-deleted")
      when "+"
        result << content_tag(:span, change.new_element, class: "diff-added")
      when "!"
        result << content_tag(:span, change.old_element, class: "diff-deleted")
        result << content_tag(:span, change.new_element, class: "diff-added")
      end
    end

    result.join.html_safe
  end

  def render_word_diff(before_text, after_text)
    return content_tag(:span, "(no change)", class: "diff-unchanged") if before_text == after_text
    return content_tag(:span, "(empty)", class: "diff-unchanged") if before_text.blank? && after_text.blank?

    before_text ||= ""
    after_text ||= ""

    require "diff/lcs"

    # Split by whitespace while preserving the whitespace
    before_words = before_text.to_s.split(/(\s+)/)
    after_words = after_text.to_s.split(/(\s+)/)

    diffs = Diff::LCS.sdiff(before_words, after_words)

    result = []

    diffs.each do |change|
      case change.action
      when "="
        result << content_tag(:span, change.old_element, class: "diff-unchanged")
      when "-"
        result << content_tag(:span, change.old_element, class: "diff-deleted")
      when "+"
        result << content_tag(:span, change.new_element, class: "diff-added")
      when "!"
        result << content_tag(:span, change.old_element, class: "diff-deleted")
        result << content_tag(:span, change.new_element, class: "diff-added")
      end
    end

    result.join.html_safe
  end
end
