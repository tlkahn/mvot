# Sees to it that each reading with a link to its page in a scan has an image of that page (#64). The command is in
# lib/tasks/manuscripts.rake.
class ReadingImages
  IMAGE = %w[dzi_path page_height page_width image_width image_height].freeze

  def self.image_dir = Rails.public_path.join("manuscripts")

  # The name for the image of a page, without its ending
  def self.image_name(folder, pdf, number)
    "#{folder}/#{File.basename(pdf, ".pdf").gsub(/[^a-zA-Z0-9_-]/, "_").gsub(/_+/, "_").downcase}_page_#{number}"
  end

  # Repairs damaged links, and gives a reading without an image the one of another reading on the same page. Shows what
  # would change, and saves it, all or nothing, if `apply` is true. False if a reading has a link, but no image.
  def run(apply: false)
    find_links
    compare
    report
    save(apply)
    @missing.empty?
  end

  private

  def find_links
    readings = Reading.where.not(pdf_link: nil).includes(:manuscript, line: [ :work, :manuscript_lines ]).order(:id)
    @links = readings.to_h { |reading| [ reading, decoded(reading.pdf_link) ] }.select { |_, link| link.is_a?(Hash) && link["url"].present? }
  end

  # The form of a reading used to encode the link as JSON again with each save
  def decoded(link) = link.is_a?(String) && link.present? ? decoded(JSON.parse(link)) : link

  def compare
    images = @links.values.select { |link| image?(link) }.index_by { |link| scan_page(link) }
    without = @links.reject { |reading, link| image?(link) || reading.manuscript_lines.any? }
    given, @missing = without.partition { |_, link| images.key?(scan_page(link)) }.map(&:to_h)
    @given = given.to_h { |reading, link| [ reading, link.merge(images[scan_page(link)].slice(*IMAGE)) ] }
    @changes = @links.merge(@given).reject { |reading, link| link == reading.pdf_link }
  end

  def image?(link) = link["dzi_path"].present? && self.class.image_dir.join(link["dzi_path"]).file?

  # The links write the same path with composed or with separate accents
  def scan_page(link) = [ scan(link).unicode_normalize(:nfc), number(link) ]
  def scan(link) = link["url"].delete_prefix("skim://").split("#").first
  def number(link) = link["page"].to_i + 1 # Links count the pages from 0

  def report
    @changes.each_key do |reading|
      show "REPAIR", reading if reading.pdf_link.is_a?(String)
      show "IMAGE", reading if @given.key?(reading)
    end
    @missing.each_key { |reading| show "NONE", reading }
    puts "Readings with a link, but without an image: #{@missing.size}"
    puts "To make their images:", commands if @missing.any?
  end

  def show(what, reading)
    place = reading.line.locus.presence || "verse #{reading.line_id}"
    puts "#{what.ljust(7)}#{reading.id}  #{reading.manuscript.siglum}  #{place}  p. #{number(@links[reading])}"
  end

  def commands
    @missing.map do |reading, link|
      %(  bin/rails "manuscripts:generate_tiles[#{scan(link)},#{number(link)},#{self.class.image_name(reading.line.work.slug, scan(link), number(link))}]")
    end.uniq
  end

  def save(apply)
    return puts("Nothing to do.") if @changes.empty?
    return puts("Nothing saved. Run again with APPLY=yes to save these changes.") unless apply

    puts "Backup: #{DatabaseBackup.create}"
    Reading.transaction { @changes.each { |reading, link| reading.update!(pdf_link: link) } }
    puts "Saved: #{@changes.size} #{"reading".pluralize(@changes.size)}"
  end
end
