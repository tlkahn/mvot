require "digest"

# A made-up witness directory, as sharada-htr writes one. Change the records and save again to try another state.
class SharadaWitness
  attr_reader :directory, :base, :pages, :lines, :cold, :align, :corrections
  attr_accessor :siglum, :manuscript_id, :transcript

  # pages: number => lines, and each line is its reading and the pieces of the verses in it: { locus => first letter }
  def initialize(root, manuscript:, base:, pages:, siglum: manuscript.siglum)
    @root, @base, @siglum, @manuscript_id = Pathname(root), base, siglum, manuscript.id
    @directory = @root.join("witnesses", siglum)
    @pages, @lines, @cold, @align = [], [], [], []
    pages.each { |number, lines| add_page(number, lines) }
  end

  def add_page(number, lines, image: "page #{number}", rotation: 0, duplicate_of: nil)
    @pages << { page: number, file: format("pages/%03d.jpg", number), sha256: Digest::SHA256.hexdigest(image), size: [ 600, 400 ], duplicate_of: duplicate_of }
    file(@pages.last[:file], image)
    lines.each.with_index(1) { |(reading, places), row| add_line(number, row, reading, places, rotation) }
  end

  def row(records, id) = records.find { |record| record[:id] == id }

  # Every line of a page is cut out again, as when its outlines change
  def segment_again(number, crops: "new")
    lines.select { |line| line[:page] == number }.each do |line|
      line[:crop_sha256] = Digest::SHA256.hexdigest("#{crops} #{line[:id]}")
      line[:polygon] = line[:polygon].map { |x, y| [ x + 5, y ] }
      row(cold, line[:id])&.store(:crop_sha256, line[:crop_sha256])
    end
  end

  # What `sharada diff` writes: the editor's reading of a line. mark: whether it is checked
  def correct(id, editor, checked: false)
    machine = row(cold, id)[:reading]
    @corrections = (@corrections || []).reject { |record| record[:id] == id } <<
      { id: id, page: row(lines, id)[:page], crop_sha256: row(lines, id)[:crop_sha256], machine: machine, editor: editor, verified: checked, changed: editor != machine }
    @transcript = (transcript || draft).sub(/^#{Regexp.escape(id)}\t.*$/, [ id, editor, ("✓" if checked) ].compact.join("\t"))
  end

  # transcript.txt before the editor touches it
  def draft
    "# transcript.txt: your transcript\n" + cold.group_by { |record| record[:page] }.map { |page, records|
      format("p%03d\n", page) + records.map { |record| "#{record[:id]}\t#{record[:reading]}\n" }.join
    }.join
  end

  def save
    write @root.join("sharada.toml"), "[paths]\nbase = \"base/text.tsv\"\n"
    write @root.join("base/text.tsv"), base_text
    write @root.join("witnesses/catalog.toml"), <<~TOML
      [[witness]]
      shelf_number = "7" # no siglum yet

      [[witness]]
      siglum = "#{siglum}"
      #{"mvot_manuscript_id = #{manuscript_id}" if manuscript_id}
      rotation = { 46 = 180 }
    TOML
    { pages:, lines:, cold:, align: align.map { |record| made_from.merge(record) }, corrections: }.each do |name, records|
      file("#{name}.jsonl", records.map { |record| "#{record.to_json}\n" }.join) if records
    end
    file("transcript.txt", transcript) if transcript
    self
  end

  def file(name, content) = write(directory.join(name), content)

  private

  def add_line(number, row, reading, places, rotation)
    id, top = format("p%03d.l%02d", number, row), 50 * row
    crop = Digest::SHA256.hexdigest("crop #{id}")
    @lines << { id: id, page: number, polygon: [ [ 100, top ], [ 500, top ], [ 500, top + 40 ], [ 100, top + 40 ] ],
                crop_sha256: crop, page_sha256: @pages.last[:sha256], rotation: rotation }
    @cold << { id: id, page: number, crop_sha256: crop, reading: reading }
    @align << { id: id, page: number, reading: reading, base: places.map { |locus, start| { locus: locus, start: start, end: start + 5, text: "" } } }
  end

  def base_text = base.map { |locus, text| "#{locus}\t#{text}\n" }.join
  def made_from = { base_sha256: Digest::SHA256.hexdigest(base_text), duplicate_pages: pages.select { |page| page[:duplicate_of] }.pluck(:page) }

  def write(path, content)
    path.dirname.mkpath
    path.write(content)
  end
end
