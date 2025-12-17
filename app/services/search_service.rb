class SearchService
  attr_reader :query

  def initialize(query)
    @query = query.to_s.strip
  end

  # Search all notes sources from Rails console:
  #   SearchService.search_notes("vācakatvena")
  #   SearchService.search_notes("vācakatvena", quiet: true)  # suppress output
  def self.search_notes(term, quiet: false)
    results = []

    # Items notes (text field)
    Item.where("notes LIKE ?", "%#{term}%").find_each do |item|
      line = item.original.line
      results << {
        source: "item",
        id: item.id,
        content: item.notes,
        form: item.form,
        locus: line.locus,
        work: line.work.name
      }
    end

    # Lines critical_apparatus (text field)
    Line.where("critical_apparatus LIKE ?", "%#{term}%").find_each do |line|
      results << {
        source: "line",
        id: line.id,
        content: line.critical_apparatus,
        locus: line.locus,
        work: line.work.name
      }
    end

    # Readings editorial_notes (text field)
    Reading.where("editorial_notes LIKE ?", "%#{term}%").includes(:line, :manuscript).find_each do |r|
      results << {
        source: "reading_editorial",
        id: r.id,
        content: r.editorial_notes,
        locus: r.line.locus,
        manuscript: r.manuscript.title
      }
    end

    # Readings apparatus_notes (jsonb field - cast to text)
    Reading.where("apparatus_notes::text LIKE ?", "%#{term}%").includes(:line, :manuscript).find_each do |r|
      results << {
        source: "reading_apparatus",
        id: r.id,
        content: r.apparatus_notes,
        locus: r.line.locus,
        manuscript: r.manuscript.title
      }
    end

    unless quiet
      if results.empty?
        puts "No results found for '#{term}'"
      else
        results.each do |r|
          puts "=" * 60
          puts "Source: #{r[:source]} | ID: #{r[:id]}"
          puts "Location: #{r[:locus]} (#{r[:work] || r[:manuscript]})"
          puts "Form: #{r[:form]}" if r[:form]
          puts "-" * 40
          puts r[:content].to_s[0..500]
        end
        puts "=" * 60
        puts "Found #{results.size} result(s)"
      end
    end

    results
  end

  def search
    return empty_results if query.blank?

    {
      verses: search_verses,
      word_definitions: search_word_definitions,
      word_usages: search_word_usages,
      translations: search_translations,
      query: query
    }
  end

  def analyze_sanskrit_fragment
    # Only analyze if query looks like Sanskrit (contains Devanagari characters)
    # and is not too short or too long
    return nil if query.blank?
    return nil if query.length < 3 || query.length > 200
    return nil unless query.match?(/[\u0900-\u097F]/) # Devanagari Unicode range

    fragment = SanskritFragment.find_or_analyze(query)
    return nil unless fragment

    {
      analysis: fragment.analysis_data,
      query: query
    }
  rescue ArgumentError => e
    Rails.logger.warn "Sanskrit fragment analysis skipped: #{e.message}"
    nil
  rescue => e
    Rails.logger.error "Sanskrit fragment analysis failed: #{e.message}"
    nil
  end

  private

  def search_verses
    # Search in Devanagari (raw_line) and IAST transliteration
    Line.where("raw_line ILIKE ? OR iast ILIKE ?", "%#{sanitize_sql_like(query)}%", "%#{sanitize_sql_like(query)}%")
        .includes(:work)
        .limit(10)
        .map do |line|
          {
            id: line.id,
            text: line.raw_line,
            iast: line.iast,
            locus: line.locus,
            work_name: line.work.name,
            work_id: line.work.id,
            translation: line.translation_en&.truncate(100),
            url: line_url_with_chapter(line)
          }
        end
  end

  def search_word_definitions
    # Search lemmas table for word definitions
    Lemma.where("lemma ILIKE ? OR iast ILIKE ?", "%#{sanitize_sql_like(query)}%", "%#{sanitize_sql_like(query)}%")
         .limit(10)
         .map do |lemma|
           {
             lemma: lemma.lemma,
             iast: lemma.iast,
             definition_html: lemma.definition_html&.truncate(200, omission: "..."),
             url: Rails.application.routes.url_helpers.query_word_entry_path(lemma.lemma)
           }
         end
  end

  def search_word_usages
    # Search items (morphological components) and return the lines they appear in
    items = Item.where("form ILIKE ? OR lemma ILIKE ?", "%#{sanitize_sql_like(query)}%", "%#{sanitize_sql_like(query)}%")
                .includes(original: { line: :work })
                .limit(20)

    # Group by line to avoid duplicates
    items.group_by { |item| item.original.line }
         .take(10)
         .map do |line, line_items|
           {
             id: line.id,
             text: line.raw_line,
             locus: line.locus,
             work_name: line.work.name,
             work_id: line.work.id,
             matching_words: line_items.map { |item| { form: item.form, lemma: item.lemma, gloss: item.gloss } }.uniq,
             occurrences: line_items.size,
             url: line_url_with_chapter(line)
           }
         end
  end

  def search_translations
    # Search English translations
    Line.where("translation_en ILIKE ?", "%#{sanitize_sql_like(query)}%")
        .includes(:work)
        .limit(10)
        .map do |line|
          {
            id: line.id,
            text: line.raw_line,
            locus: line.locus,
            work_name: line.work.name,
            work_id: line.work.id,
            translation: line.translation_en,
            url: line_url_with_chapter(line)
          }
        end
  end

  def line_url_with_chapter(line)
    chapter = line.chapter
    if chapter
      Rails.application.routes.url_helpers.work_lines_path(line.work, chapter: chapter, anchor: "line-#{line.id}")
    else
      Rails.application.routes.url_helpers.work_lines_path(line.work, anchor: "line-#{line.id}")
    end
  end

  def empty_results
    {
      verses: [],
      word_definitions: [],
      word_usages: [],
      translations: [],
      query: query
    }
  end

  def sanitize_sql_like(string)
    # Escape special SQL LIKE characters
    string.gsub(/[%_]/) { |match| "\\#{match}" }
  end
end
