require "digest"
require "tomlrb"

# Imports the pages of one manuscript, their lines and the verses in them, from the files that sharada-htr
# writes (#60). The command is in lib/tasks/manuscripts.rake.
class ManuscriptLinesImport
  class Conflict < StandardError; end

  def initialize(directory)
    @directory = Pathname(directory).expand_path
    @notes = []
  end

  # Shows what would change. Saves it, all or nothing, if `apply` is true.
  def run(apply: false)
    find_manuscript
    read_records
    check_records
    read_editor
    find_verses
    compare
    report
    return finish("Nothing to do.") if [ @changed, @gone, @images ].all?(&:empty?)
    return finish("Nothing saved. Run again with APPLY=yes to save these changes.") unless apply

    puts "Backup: #{DatabaseBackup.create}"
    copy_images
    save
    finish("Saved.")
  rescue Conflict => e
    puts "STOP   #{e.message}"
    finish("Nothing saved.", ok: false)
  end

  private

  def find_manuscript
    siglum = @directory.basename.to_s
    entry = toml("witnesses/catalog.toml").fetch("witness", []).find { |witness| witness["siglum"] == siglum }
    id = entry&.fetch("mvot_manuscript_id", nil) or raise Conflict, "#{siglum} has no mvot_manuscript_id in catalog.toml"
    @manuscript = Manuscript.find_by(id: id) or raise Conflict, "mvot has no manuscript #{id}, which is the mvot_manuscript_id of #{siglum}"
    raise Conflict, "manuscript #{id} is #{@manuscript.siglum} in mvot, not #{siglum}" unless @manuscript.siglum == siglum
  end

  def read_records
    @pages = jsonl("pages", "page")
    @lines, @cold, @align = %w[lines cold align].map { |name| jsonl(name, "id") }
    base = read(root.join(toml("sharada.toml").dig("paths", "base")))
    @base = base.lines(chomp: true).to_h { |row| row.split("\t", 2) }
    @base_sha256 = Digest::SHA256.hexdigest(base)
    # A page can have been read before the catalog said that it repeats another.
    @repeated = @pages.select { |page| page["duplicate_of"] }.pluck("page")
    @cold.reject! { |row| @repeated.include?(row["page"]) }
  end

  # Each step of sharada-htr works on the files of the step before. If one was run again, the files after it are old:
  # a line, a reading or a verse can then belong to another part of the image.
  def check_records
    pages, lines, cold, align = @pages.index_by { |page| page["page"] }, by_id(@lines), by_id(@cold), by_id(@align)

    @pages.each do |page|
      file = @directory.join(page["file"])
      raise Conflict, "page #{page["page"]}: #{file} is not a .jpg or .png file" unless ManuscriptPage::IMAGE.match?(image_name(page))
      raise Conflict, "page #{page["page"]}: there is no #{file}" unless file.file?
      raise Conflict, "page #{page["page"]}: #{file} is not the image in pages.jsonl" unless sha256(file) == page["sha256"]
    end
    stop_at(@lines, "not on a page in pages.jsonl") { |line| !pages.key?(line["page"]) || @repeated.include?(line["page"]) }
    stop_at(@lines, "the page has a new image: run sharada segment again") { |line| line["page_sha256"] != pages[line["page"]]["sha256"] }
    stop_at(@lines, "its outline is not a list of points") { |line| !outline?(line["polygon"]) }
    stop_at(@cold, "the reading is of another crop: run sharada read --cold again") { |row| row["crop_sha256"] != lines.dig(row["id"], "crop_sha256") }
    raise Conflict, "align.jsonl was made from another base text: run sharada align again" if @align.any? { |row| row["base_sha256"] != @base_sha256 }
    stop_at(@align, "the verses were found for another reading or other pages: run sharada align again") do |row|
      row["reading"] != cold.dig(row["id"], "reading") || row["duplicate_pages"] != @repeated
    end
    stop_at(@cold, "it has a reading but is not in align.jsonl: run sharada align again") { |row| !align.key?(row["id"]) }
  end

  # The editor corrects transcript.txt, and `sharada diff` writes it to corrections.jsonl with the crops that the lines
  # had. A line that is still as in the draft, and not checked, is the machine's.
  def read_editor
    @editor = {}
    file = @directory.join("transcript.txt")
    return unless file.exist?

    rows = read(file).delete_prefix("\uFEFF").lines(chomp: true).reject { |row| row.blank? || row.start_with?("#") }.map { |row| row.split("\t").map(&:strip) }
    done = rows.filter_map { |name, mark| name[/\Ap(\d+)\z/, 1]&.to_i if mark.to_s.casecmp?("done") }
    lines, cold = by_id(@lines), by_id(@cold)
    corrections = @directory.join("corrections.jsonl").exist? ? by_id(jsonl("corrections", "id")) : {}

    touched = rows.filter_map do |id, reading, mark|
      next if id.match?(/\Ap\d+\z/)

      row = { "id" => id, "reading" => reading.to_s.unicode_normalize(:nfc), "checked" => mark.present? || done.include?(lines.dig(id, "page")) }
      row if row["checked"] || row["reading"] != cold.dig(id, "reading").to_s.tr("\t", " ").unicode_normalize(:nfc)
    end
    stop_at(touched, "transcript.txt was changed after corrections.jsonl was made: run sharada diff again") do |row|
      corrections[row["id"]]&.values_at("editor", "verified") != row.values_at("reading", "checked")
    end

    old, now = touched.partition { |row| corrections[row["id"]]["crop_sha256"] != lines.dig(row["id"], "crop_sha256") }
    @notes << "the editor's reading of #{old.pluck("id").to_sentence} is of an old crop and is left out: check it and run sharada diff again" if old.any?
    @editor = by_id(now)
  end

  # The verse in mvot for each name in the base text
  def find_verses
    in_mvot = @manuscript.work.lines.in_text_order.to_a
    @verses = @base.keys.reject { |name| name.include?("+") }.index_with { |locus| in_mvot.find { |line| line.locus == locus } }
    numbered = @verses.keys
    used = @align.flat_map { |row| row["base"].pluck("locus") }.uniq
    missing = used.select { |name| @verses.key?(name) && @verses[name].nil? }
    raise Conflict, "mvot does not have #{missing.to_sentence}" if missing.any?
    twice = in_mvot.map(&:locus).tally.select { |locus, count| count > 1 && used.include?(locus) }.keys
    raise Conflict, "mvot has #{twice.to_sentence} more than once" if twice.any?

    # "VBT 1.6+2" is the second line without a number after VBT 1.6. mvot has it between the same two verses, with
    # another locus or none. The same words can come after another verse too, so the place counts and not only the text.
    (used - numbered).each do |name|
      after = name.sub(/\+\d+\z/, "")
      from = in_mvot.index(@verses[after]) if @verses[after]
      to = numbered.drop(numbered.index(after) + 1).filter_map { |locus| in_mvot.index(@verses[locus]) }.first if from
      found = from ? in_mvot[from + 1...to].select { |line| letters(line.iast) == letters(@base[name]) } : []
      raise Conflict, "mvot has no line after #{after} with the text of #{name}: #{@base[name]}" unless found.one?

      @verses[name] = found.first
    end

    different = used.reject { |name| letters(@verses[name].iast) == letters(@base[name]) }
    @notes << "mvot has another text for #{different.to_sentence} than the base text of sharada-htr" if different.any?
  end

  def compare
    records = page_records
    saved = @manuscript.pages.includes(lines: :places).to_h { |page| [ page.number, saved_record(page) ] }
    @changed = records.reject { |number, record| saved[number] == record }
    @gone = saved.keys - records.keys
    @images = @pages.uniq { |page| page["sha256"] }.reject { |page| image_file(page).exist? && sha256(image_file(page)) == page["sha256"] }
  end

  # number => what should be saved for the page
  def page_records
    cold = by_id(@cold)
    places = place_records
    lines = @lines.group_by { |line| line["page"] }
    @pages.to_h do |page|
      on_page = lines.fetch(page["page"], [])
      width, height = page["size"]
      [ page["page"], {
        number: page["page"], image: image_name(page), width: width, height: height,
        rotation: on_page.first&.dig("rotation").to_i, duplicate_of: page["duplicate_of"],
        lines: on_page.map.with_index(1) do |line, position|
          { key: line["id"], position: position, outline: line["polygon"], crop_sha256: line["crop_sha256"],
            machine_reading: cold.dig(line["id"], "reading"), editor_reading: @editor.dig(line["id"], "reading"),
            checked: @editor.dig(line["id"], "checked") || false,
            places: places.fetch(line["id"], {}) }
        end
      } ]
    end
  end

  # line => { id of the verse => position of the line among the lines of this verse }
  def place_records
    pieces = @align.flat_map { |row| row["base"].map { |piece| { verse: @verses[piece["locus"]].id, line: row["id"], page: row["page"], start: piece["start"] } } }
    pieces.group_by { |piece| piece[:verse] }.each_with_object({}) do |(verse, of_verse), places|
      # The pages can be bound or scanned out of order, so the page where the verse starts comes first. On a page the
      # lines stay in their order, also if the scribe wrote the verse twice.
      pages = of_verse.group_by { |piece| piece[:page] }.sort_by { |page, on_page| [ on_page.pluck(:start).min, page ] }
      pages.flat_map(&:last).each_with_index { |piece, position| (places[piece[:line]] ||= {})[verse] = position }
    end
  end

  def saved_record(page)
    page.attributes.symbolize_keys.slice(:number, :image, :width, :height, :rotation, :duplicate_of).merge(
      lines: page.lines.map do |line|
        line.attributes.symbolize_keys.slice(:key, :position, :outline, :crop_sha256, :machine_reading, :editor_reading, :checked)
            .merge(places: line.places.to_h { |place| [ place.line_id, place.position ] })
      end
    )
  end

  def report
    placed = @align.count { |row| row["base"].any? }
    checked = @editor.values.count { |row| row["checked"] }
    puts "#{@manuscript.siglum}: #{@pages.size} pages, #{@lines.size} lines, #{placed} with a verse, #{checked} checked"
    @notes.each { |note| puts "NOTE   #{note}" }
    @changed.each { |number, record| puts "PAGE   #{number}: #{record[:lines].size} lines" }
    @gone.each { |number| puts "PAGE   #{number}: deleted" }
    puts "IMAGES #{@images.size} to copy to #{ManuscriptPage.image_dir}" if @images.any?
  end

  def copy_images
    ManuscriptPage.image_dir.mkpath
    @images.each do |page|
      unfinished = Pathname("#{image_file(page)}.unfinished")
      FileUtils.cp(@directory.join(page["file"]), unfinished)
      unfinished.rename(image_file(page))
    end
  end

  # The lines of a page are replaced as a whole: when a page is segmented again, a name can go to another line.
  def save
    ActiveRecord::Base.transaction do
      @manuscript.pages.where(number: @gone).delete_all
      @changed.each do |number, record|
        page = @manuscript.pages.find_or_initialize_by(number: number)
        page.update!(record.except(:lines))
        page.lines.delete_all(:delete_all)
        record[:lines].each do |line|
          saved = page.lines.create!(line.except(:places))
          line[:places].each { |verse, position| saved.places.create!(line_id: verse, position: position) }
        end
      end
    end
  end

  # A text without its spaces, dandas and other signs
  def letters(text) = text.to_s.unicode_normalize(:nfc).downcase.gsub(/[^[:alpha:]\p{M}]/, "")

  def image_name(page) = "#{page["sha256"]}#{File.extname(page["file"])}"
  def image_file(page) = ManuscriptPage.image_dir.join(image_name(page))
  def root = @directory.join("../..")
  def by_id(rows) = rows.index_by { |row| row["id"] }
  def sha256(file) = Digest::SHA256.file(file).hexdigest
  def outline?(points) = points.is_a?(Array) && points.size > 2 && points.all? { |point| point.is_a?(Array) && point.size == 2 && point.all?(Numeric) }

  # Raises if the block is true for any of the rows. Names the first ones.
  def stop_at(rows, message, &)
    names = rows.select(&).pluck("id")
    raise Conflict, "#{names.first(5).join(", ")}#{" and #{names.size - 5} more" if names.size > 5}: #{message}" if names.any?
  end

  def read(file)
    file.read(encoding: "UTF-8")
  rescue SystemCallError => e
    raise Conflict, e.message
  end

  def toml(name)
    Tomlrb.parse(read(root.join(name)))
  rescue Tomlrb::ParseError => e
    raise Conflict, "#{name}: #{e.message}"
  end

  def jsonl(name, key)
    rows = read(@directory.join("#{name}.jsonl")).lines.map.with_index(1) do |row, number|
      JSON.parse(row)
    rescue JSON::ParserError
      raise Conflict, "#{name}.jsonl: line #{number} cannot be read"
    end
    twice = rows.pluck(key).tally.select { |_, count| count > 1 }.keys
    raise Conflict, "#{name}.jsonl: #{twice.to_sentence} is given twice" if twice.any?

    rows
  end

  def finish(message, ok: true)
    puts message
    ok
  end
end
